#include "a2chat.h"
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <assert.h>

static char acc[256];
static unsigned accn;

static void collect(char ch, void *user)
{
    (void)user;
    if (accn + 1 < sizeof(acc)) {
        acc[accn++] = ch;
        acc[accn] = 0;
    }
}

static void collect_span(const char *p, unsigned n, void *user)
{
    while (n--) {
        collect(*p++, user);
    }
}

/* Feed a file through jsonscan_feed_buf in 64-byte windows, the way the
 * Apple's receive loop does. */
static void feed_file_buf(struct jsonscan *j, const char *path)
{
    FILE *f = fopen(path, "rb");
    char win[64];
    size_t n;
    assert(f);
    while ((n = fread(win, 1, sizeof(win), f)) > 0) {
        jsonscan_feed_buf(j, win, (unsigned)n);
    }
    fclose(f);
}

static void feed_file(struct jsonscan *j, const char *path)
{
    FILE *f = fopen(path, "rb");
    int c;
    assert(f);
    while ((c = fgetc(f)) != EOF) {
        jsonscan_feed(j, (char)c);
    }
    fclose(f);
}

int main(void)
{
    struct jsonscan j;
    struct a2cfg c;
    FILE *f;

    jsonscan_init(&j);
    j.on_content = collect;
    accn = 0;
    acc[0] = 0;
    feed_file(&j, "fixtures/stream_hello.ndjson");
    if (strcmp(acc, "Hello world") != 0) {
        fprintf(stderr, "content got '%s'\n", acc);
        return 1;
    }
    if (!j.done) {
        fprintf(stderr, "expected done\n");
        return 1;
    }
    if (j.eval_count != 7 || j.prompt_eval_count != 3) {
        fprintf(stderr, "eval_count %u prompt %u\n", j.eval_count,
                j.prompt_eval_count);
        return 1;
    }

    /* llama.cpp streams OpenAI chunks. completion_tokens is the count. */
    {
        static const char sse[] =
            "data: {\"choices\":[{\"delta\":{\"content\":\"Hi\"}}]}\n"
            "data: {\"usage\":{\"completion_tokens\":4}}\n";
        jsonscan_init(&j);
        j.on_content = collect;
        accn = 0;
        acc[0] = 0;
        jsonscan_feed_buf(&j, sse, (unsigned)(sizeof(sse) - 1));
        if (strcmp(acc, "Hi") != 0 || j.eval_count != 4) {
            fprintf(stderr, "llama sse '%s' tokens %u\n", acc, j.eval_count);
            return 1;
        }
    }

    /* Strata and other Python gateways emit a space after ':'. Reasoning
     * must stay hidden, and a receive window may split "content": "Hi". */
    {
        static const char sse[] =
            ": keep-alive\n\n"
            "data: {\"choices\": [{\"delta\": {\"role\": \"assistant\", \"content\": \"\"}}]}\n"
            "data: {\"choices\": [{\"delta\": {\"reasoning_content\": \"hmm\"}}]}\n"
            "data: {\"choices\": [{\"delta\": {\"content\": \"Hi\"}}]}\n"
            "data: {\"usage\": {\"completion_tokens\": 4}}\n";
        static const unsigned wins[] = { 64, 1, 3 };
        unsigned w;

        for (w = 0; w < sizeof(wins) / sizeof(wins[0]); w++) {
            unsigned off = 0;
            unsigned n = (unsigned)(sizeof(sse) - 1);

            jsonscan_init(&j);
            j.on_content = collect;
            j.on_span = collect_span;
            accn = 0;
            acc[0] = 0;
            while (off < n) {
                unsigned chunk = wins[w];
                if (chunk > n - off) {
                    chunk = n - off;
                }
                jsonscan_feed_buf(&j, sse + off, chunk);
                off += chunk;
            }
            if (strcmp(acc, "Hi") != 0 || j.eval_count != 4) {
                fprintf(stderr, "spaced sse (window %u) '%s' tokens %u\n",
                        wins[w], acc, j.eval_count);
                return 1;
            }
        }

        jsonscan_init(&j);
        j.on_content = collect;
        accn = 0;
        acc[0] = 0;
        {
            const char *p = sse;
            while (*p) {
                jsonscan_feed(&j, *p++);
            }
        }
        if (strcmp(acc, "Hi") != 0) {
            fprintf(stderr, "spaced sse byte scanner '%s'\n", acc);
            return 1;
        }
    }

    {
        static const char whole[] =
            "{\"choices\": [{\"message\": {\"role\": \"assistant\", "
            "\"reasoning_content\": \"plan\", \"content\": \"Hello\"}}], "
            "\"usage\": {\"completion_tokens\": 9}}";
        jsonscan_init(&j);
        j.on_content = collect;
        j.on_span = collect_span;
        accn = 0;
        acc[0] = 0;
        jsonscan_feed_buf(&j, whole, (unsigned)(sizeof(whole) - 1));
        if (strcmp(acc, "Hello") != 0 || j.eval_count != 9) {
            fprintf(stderr, "spaced whole '%s' tokens %u\n", acc, j.eval_count);
            return 1;
        }
    }

    /* This llama.cpp omits usage. The stop chunk still has predicted_n.
     * prompt_n must not be taken as the reply length. */
    {
        static const char sse[] =
            "data: {\"choices\":[{\"delta\":{\"content\":\"Hi\"}}]}\n"
            "data: {\"timings\":{\"prompt_n\":12,\"predicted_n\":40}}\n";
        jsonscan_init(&j);
        j.on_content = collect;
        accn = 0;
        acc[0] = 0;
        jsonscan_feed_buf(&j, sse, (unsigned)(sizeof(sse) - 1));
        if (strcmp(acc, "Hi") != 0 || j.eval_count != 40) {
            fprintf(stderr, "predicted_n '%s' tokens %u\n", acc, j.eval_count);
            return 1;
        }
    }

    /* UTF-8 and \u escapes come out as ASCII, whether a sequence arrives
     * in one receive window or split across several. */
    {
        static const char want[] =
            "I'm 80's cafe - \"hi\"... spell-book ? ok|'xe?y";
        static const unsigned wins[] = { 64, 1, 3 };
        unsigned w;

        for (w = 0; w < sizeof(wins) / sizeof(wins[0]); w++) {
            FILE *uf = fopen("fixtures/utf8.ndjson", "rb");
            char win[64];
            size_t n;

            assert(uf);
            jsonscan_init(&j);
            j.on_content = collect;
            j.on_span = collect_span;
            accn = 0;
            acc[0] = 0;
            while ((n = fread(win, 1, wins[w], uf)) > 0) {
                jsonscan_feed_buf(&j, win, (unsigned)n);
            }
            fclose(uf);
            if (strcmp(acc, want) != 0 || j.eval_count != 5) {
                fprintf(stderr, "utf8 (window %u) got '%s'\n", wins[w], acc);
                return 1;
            }
        }
    }

    /* STREAM=0: one JSON object, reasoning first, through the fast path. */
    jsonscan_init(&j);
    j.on_content = collect;
    j.on_span = collect_span;
    accn = 0;
    acc[0] = 0;
    feed_file_buf(&j, "fixtures/chat_whole.json");
    if (strcmp(acc, "Here are ideas:\n- **Witch**: hat, broom\n"
                    "- **Ghost**: a sheet") != 0) {
        fprintf(stderr, "whole reply content got '%s'\n", acc);
        return 1;
    }
    if (j.eval_count != 42) {
        fprintf(stderr, "whole reply eval_count %u\n", j.eval_count);
        return 1;
    }

    jsonscan_init(&j);
    j.on_content = collect;
    accn = 0;
    acc[0] = 0;
    feed_file(&j, "fixtures/tool_list.ndjson");
    if (!j.has_tool || strcmp(j.tool_name, "list_dir") != 0) {
        fprintf(stderr, "tool name '%s'\n", j.tool_name);
        return 1;
    }
    if (strcmp(j.arg_path, "/HDD") != 0) {
        fprintf(stderr, "path '%s'\n", j.arg_path);
        return 1;
    }

    cfg_defaults(&c);
    cfg_parse_line(&c, "HOST=10.0.0.5");
    cfg_parse_line(&c, "SLOT=4");
    cfg_parse_line(&c, "MAXHIST=8192");
    if (strcmp(c.host, "10.0.0.5") || c.slot != 4 || c.maxhist != 8192) {
        fprintf(stderr, "config parse fail\n");
        return 1;
    }
    cfg_parse_line(&c, "host=10.1.2.3");
    cfg_parse_line(&c, "model=phi3");
    if (strcmp(c.host, "10.1.2.3") || strcmp(c.model, "phi3")) {
        fprintf(stderr, "config case fail\n");
        return 1;
    }
    g_api_lock = 0;
    cfg_parse_line(&c, "PORT=40114");
    if (cfg_is_olla(&c) || !cfg_use_openai(&c) ||
        strcmp(cfg_api_path(&c, "/api/chat"), "/v1/chat/completions") ||
        strcmp(cfg_api_path(&c, "/api/tags"), "/v1/models")) {
        fprintf(stderr, "port must not select API '%s'\n",
                cfg_api_path(&c, "/api/chat"));
        return 1;
    }
    cfg_parse_line(&c, "API=OLLA");
    if (!cfg_is_olla(&c) || cfg_use_openai(&c) ||
        strcmp(cfg_api_path(&c, "/api/chat"), "/olla/ollama/api/chat") ||
        strcmp(cfg_api_path(&c, "/api/tags"), "/olla/ollama/api/tags")) {
        fprintf(stderr, "olla path fail '%s'\n", cfg_api_path(&c, "/api/chat"));
        return 1;
    }
    if (c.stream != 1) {
        fprintf(stderr, "STREAM default %u\n", c.stream);
        return 1;
    }
    cfg_parse_line(&c, "STREAM=0");
    if (c.stream != 0) {
        fprintf(stderr, "STREAM=0 parse fail\n");
        return 1;
    }
    cfg_parse_line(&c, "stream=1");
    if (c.stream != 1) {
        fprintf(stderr, "stream=1 parse fail\n");
        return 1;
    }
    cfg_parse_line(&c, "API=OPENAI");
    cfg_parse_line(&c, "PORT=11434");
    if (!cfg_use_openai(&c) ||
        strcmp(cfg_api_path(&c, "/api/chat"), "/v1/chat/completions")) {
        fprintf(stderr, "API=OPENAI path fail\n");
        return 1;
    }
    cfg_parse_line(&c, "API=LLAMA");
    if (!cfg_use_openai(&c) ||
        strcmp(cfg_api_path(&c, "/api/chat"), "/v1/chat/completions")) {
        fprintf(stderr, "API=LLAMA path fail\n");
        return 1;
    }
    cfg_parse_line(&c, "API=OLLAMA");
    cfg_parse_line(&c, "PORT=8080");
    if (cfg_use_openai(&c) || strcmp(cfg_api_path(&c, "/api/chat"), "/api/chat")) {
        fprintf(stderr, "API=OLLAMA path fail '%s'\n", cfg_api_path(&c, "/api/chat"));
        return 1;
    }
    c.api = A2CHAT_API_AUTO;
    g_api_lock = A2CHAT_API_OLLAMA;
    if (cfg_use_openai(&c) || strcmp(cfg_api_path(&c, "/api/chat"), "/api/chat")) {
        fprintf(stderr, "fallback lock failed\n");
        return 1;
    }
    g_api_lock = 0;
    if (!cfg_use_openai(&c)) {
        fprintf(stderr, "auto should default to OpenAI\n");
        return 1;
    }
    cfg_parse_line(&c, "API=OLLAMA");
    {
        FILE *cf = fopen("fixtures/cr.cfg", "wb");
        assert(cf);
        fputs("HOST=192.168.4.20\rMODEL=qwen2.5\r", cf);
        fclose(cf);
        if (cfg_load(&c, "fixtures/cr.cfg") != 0 ||
            strcmp(c.host, "192.168.4.20") || strcmp(c.model, "qwen2.5")) {
            fprintf(stderr, "CR cfg load fail host='%s' model='%s'\n", c.host, c.model);
            return 1;
        }
    }

    f = fopen("fixtures/body.json", "w");
    assert(f);
    json_write_prelude(f, "llama3.1");
    fputs("{\"role\":\"user\",\"content\":\"", f);
            json_escape_fwrite(f, "say \"hi\"\n", 9);
    fputs("\"}", f);
    json_write_tools(f);
    json_write_epilogue(f);
    fclose(f);
    f = fopen("fixtures/body.json", "r");
    assert(f);
    {
        char *all;
        long sz;
        fseek(f, 0, SEEK_END);
        sz = ftell(f);
        fseek(f, 0, SEEK_SET);
        all = malloc((size_t)sz + 1);
        fread(all, 1, (size_t)sz, f);
        all[sz] = 0;
        fclose(f);
        if (!strstr(all, "\"model\":\"llama3.1\"") || !strstr(all, "say \\\"hi\\\"") ||
            !strstr(all, "],\"tools\"") || !strstr(all, "list_dir") ||
            all[strlen(all) - 1] != '}') {
            fprintf(stderr, "body assembly fail: %s\n", all);
            free(all);
            return 1;
        }
        free(all);
    }
    {
        FILE *pf = fopen("fixtures/prefix.cfg", "wb");
        assert(pf);
        fputs("PREFIX=/a2.desktop/a2chat/\r", pf);
        fclose(pf);
        if (cfg_load(&c, "fixtures/prefix.cfg") != 0 ||
            strcmp(c.prefix, "/a2.desktop/a2chat") != 0) {
            fprintf(stderr, "prefix normalize fail '%s'\n", c.prefix);
            return 1;
        }
    }
    {
        FILE *in = fopen("fixtures/hi.bas.txt", "wb");
        FILE *tok;
        FILE *out;
        char listing[80];

        assert(in);
        fputs("10 PRINT \"HI\"\n20 END\n", in);
        fclose(in);
        in = fopen("fixtures/hi.bas.txt", "rb");
        tok = fopen("fixtures/hi.tok", "wb");
        assert(in && tok);
        if (bas_tokenize(in, tok) != 0) {
            fprintf(stderr, "tokenize fail\n");
            return 1;
        }
        fclose(in);
        fclose(tok);
        tok = fopen("fixtures/hi.tok", "rb");
        out = fopen("fixtures/hi.list", "wb");
        assert(tok && out);
        if (bas_detokenize(tok, out) != 0) {
            fprintf(stderr, "detokenize fail\n");
            return 1;
        }
        fclose(tok);
        fclose(out);
        in = fopen("fixtures/hi.list", "rb");
        assert(in);
        memset(listing, 0, sizeof(listing));
        fread(listing, 1, sizeof(listing) - 1, in);
        fclose(in);
        if (!strstr(listing, "PRINT") || !strstr(listing, "HI") ||
            !strstr(listing, "20 END")) {
            fprintf(stderr, "roundtrip got '%s'\n", listing);
            return 1;
        }
    }

    puts("host tests ok");
    return 0;
}
