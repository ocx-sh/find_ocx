/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 The OCX Authors */

/*
 * A stand-in for the ocx binary: a real executable on every operating system, so a test can hand
 * the module a "fake ocx" where a shell script is no program (Windows). Its behaviour is the text file
 * <own path>.conf, one `key=value` per line:
 *
 *   log=<file>        append one line per call: the arguments joined by single spaces
 *   envlog=1          log `CALL: <arguments>` and then `ENV: <sorted OCX_ variables, OCX_HOME left out, each followed by a space>`
 *   marker=<file>     create the file on every call
 *   forward=<file>    a program that gets the call when no rule matches: same arguments, same standard streams, its exit code
 *   rule=<glob> TAB <stdout file> TAB <stderr file> TAB <exit code> TAB <sleep seconds>
 *                     the first rule whose glob (`*` and `?`) matches the joined arguments answers: sleep, copy the
 *                     two files (an empty name copies nothing), exit with the code. Trailing fields may be left out.
 *
 * Without a matching rule and without `forward` the call fails with 70. The own path comes from the
 * platform call, never from argv[0]. Standard C and the platform's process API only; no OCX logic.
 */

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <fcntl.h>
#include <io.h>
#include <windows.h>
#else
#include <limits.h>
#include <unistd.h>
#ifdef __APPLE__
#include <mach-o/dyld.h>
#endif
extern char **environ;
#endif

#define FAIL_CODE 70

static void die(const char *what, const char *detail) {
  fprintf(stderr, "ocxfake: %s%s%s\n", what, detail ? ": " : "", detail ? detail : "");
  exit(FAIL_CODE);
}

#ifdef _WIN32
static char *to_utf8(const wchar_t *w) {
  int n = WideCharToMultiByte(CP_UTF8, 0, w, -1, NULL, 0, NULL, NULL);
  char *s = malloc((size_t)n);
  if (!s) die("out of memory", NULL);
  WideCharToMultiByte(CP_UTF8, 0, w, -1, s, n, NULL, NULL);
  return s;
}

static wchar_t *to_wide(const char *s) {
  int n = MultiByteToWideChar(CP_UTF8, 0, s, -1, NULL, 0);
  wchar_t *w = malloc((size_t)n * sizeof(wchar_t));
  if (!w) die("out of memory", NULL);
  MultiByteToWideChar(CP_UTF8, 0, s, -1, w, n);
  return w;
}

static FILE *open_file(const char *path, const char *mode) {
  wchar_t *wp = to_wide(path), *wm = to_wide(mode);
  FILE *f = _wfopen(wp, wm);
  free(wp);
  free(wm);
  return f;
}

static void pause_seconds(int s) { Sleep((DWORD)s * 1000); }
#else
#define open_file fopen
static void pause_seconds(int s) { sleep((unsigned)s); }
#endif

#ifndef _WIN32
static char *dup_n(const char *s, size_t n) {
  char *copy = malloc(n + 1);
  if (!copy) die("out of memory", NULL);
  memcpy(copy, s, n);
  copy[n] = '\0';
  return copy;
}
#endif

static char *own_path(void) {
#ifdef _WIN32
  wchar_t buf[32768];
  DWORD n = GetModuleFileNameW(NULL, buf, 32768);
  if (n == 0 || n >= 32768) die("cannot find the own path", NULL);
  return to_utf8(buf);
#elif defined(__APPLE__)
  char buf[PATH_MAX * 4];
  uint32_t size = sizeof buf;
  if (_NSGetExecutablePath(buf, &size) != 0) die("cannot find the own path", NULL);
  return dup_n(buf, strlen(buf));
#else
  char buf[PATH_MAX * 4];
  ssize_t n = readlink("/proc/self/exe", buf, sizeof buf - 1);
  if (n < 0) die("cannot find the own path", NULL);
  return dup_n(buf, (size_t)n);
#endif
}

/* `*` matches any run, `?` one character. */
static int glob_match(const char *p, const char *s) {
  const char *star = NULL, *mark = NULL;
  while (*s) {
    if (*p == '*') {
      star = p++;
      mark = s;
    } else if (*p == '?' || *p == *s) {
      p++;
      s++;
    } else if (star) {
      p = star + 1;
      s = ++mark;
    } else {
      return 0;
    }
  }
  while (*p == '*') p++;
  return *p == '\0';
}

typedef struct {
  char *glob, *out, *err;
  int code, sleep;
} Rule;

static const char *log_path, *marker_path, *forward_path;
static int env_log;
static Rule *rules;
static size_t rule_count;

static char *read_conf(const char *path) {
  FILE *f = open_file(path, "rb");
  if (!f) die("cannot read the configuration", path);
  size_t cap = 4096, len = 0;
  char *buf = malloc(cap);
  if (!buf) die("out of memory", NULL);
  size_t got;
  while ((got = fread(buf + len, 1, cap - len - 1, f)) > 0) {
    len += got;
    if (cap - len < 2) {
      cap *= 2;
      buf = realloc(buf, cap);
      if (!buf) die("out of memory", NULL);
    }
  }
  fclose(f);
  buf[len] = '\0';
  return buf;
}

static void parse_rule(char *value) {
  char *fields[5] = {value, "", "", "0", "0"};
  int n = 1;
  for (char *c = value; *c && n < 5; c++) {
    if (*c == '\t') {
      *c = '\0';
      fields[n++] = c + 1;
    }
  }
  rules = realloc(rules, (rule_count + 1) * sizeof(Rule));
  if (!rules) die("out of memory", NULL);
  Rule *r = &rules[rule_count++];
  r->glob = fields[0];
  r->out = fields[1];
  r->err = fields[2];
  r->code = atoi(fields[3]);
  r->sleep = atoi(fields[4]);
}

static void parse_conf(char *text) {
  for (char *line = strtok(text, "\n"); line; line = strtok(NULL, "\n")) {
    size_t n = strlen(line);
    if (n && line[n - 1] == '\r') line[n - 1] = '\0';
    char *eq = strchr(line, '=');
    if (!eq) continue;
    *eq = '\0';
    char *value = eq + 1;
    if (!strcmp(line, "log")) log_path = value;
    else if (!strcmp(line, "envlog")) env_log = *value == '1';
    else if (!strcmp(line, "marker")) marker_path = value;
    else if (!strcmp(line, "forward")) forward_path = value;
    else if (!strcmp(line, "rule")) parse_rule(value);
  }
}

static int cmp_str(const void *a, const void *b) { return strcmp(*(char *const *)a, *(char *const *)b); }

/* The OCX_ variables of the environment, sorted, OCX_HOME left out, each followed by one space. */
static char *ocx_env_line(void) {
  char **names = NULL;
  size_t count = 0;
#ifdef _WIN32
  wchar_t *block = GetEnvironmentStringsW();
  for (wchar_t *e = block; *e; e += wcslen(e) + 1) {
    char *s = to_utf8(e);
    if (!strncmp(s, "OCX_", 4) && strncmp(s, "OCX_HOME=", 9)) {
      names = realloc(names, (count + 1) * sizeof(char *));
      names[count++] = s;
    }
  }
#else
  for (char **e = environ; *e; e++) {
    if (!strncmp(*e, "OCX_", 4) && strncmp(*e, "OCX_HOME=", 9)) {
      names = realloc(names, (count + 1) * sizeof(char *));
      names[count++] = *e;
    }
  }
#endif
  if (count) qsort(names, count, sizeof(char *), cmp_str);
  size_t total = 1;
  for (size_t i = 0; i < count; i++) total += strlen(names[i]) + 1;
  char *out = malloc(total), *w = out;
  if (!out) die("out of memory", NULL);
  for (size_t i = 0; i < count; i++) w += sprintf(w, "%s ", names[i]);
  *w = '\0';
  return out;
}

static void append_text(const char *path, const char *text) {
  FILE *f = open_file(path, "ab");
  if (!f) die("cannot write", path);
  fputs(text, f);
  fclose(f);
}

static void copy_file(const char *path, FILE *to) {
  if (!*path) return;
  FILE *f = open_file(path, "rb");
  if (!f) die("cannot read", path);
  char buf[8192];
  size_t got;
  while ((got = fread(buf, 1, sizeof buf, f)) > 0) fwrite(buf, 1, got, to);
  fclose(f);
  fflush(to);
}

static void forward_call(char **args, int nargs);
static int run(char **args, int nargs);

#ifdef _WIN32
int main(void) {
  _setmode(_fileno(stdout), _O_BINARY);
  _setmode(_fileno(stderr), _O_BINARY);
  int wargc = 0;
  wchar_t **wargv = CommandLineToArgvW(GetCommandLineW(), &wargc);
  if (!wargv) die("cannot read the command line", NULL);
  char **args = malloc((size_t)wargc * sizeof(char *));
  if (!args) die("out of memory", NULL);
  for (int i = 0; i < wargc; i++) args[i] = to_utf8(wargv[i]);
  return run(args, wargc);
}
#else
int main(int argc, char **argv) { return run(argv, argc); }
#endif

static int run(char **args, int nargs) {
  char *self = own_path();
  char *conf_path = malloc(strlen(self) + 6);
  if (!conf_path) die("out of memory", NULL);
  sprintf(conf_path, "%s.conf", self);
  parse_conf(read_conf(conf_path));

  size_t len = 1;
  for (int i = 1; i < nargs; i++) len += strlen(args[i]) + 1;
  char *joined = malloc(len), *w = joined;
  if (!joined) die("out of memory", NULL);
  *w = '\0';
  for (int i = 1; i < nargs; i++) w += sprintf(w, "%s%s", i > 1 ? " " : "", args[i]);

  if (log_path) {
    char *line;
    if (env_log) {
      char *env = ocx_env_line();
      line = malloc(strlen(joined) + strlen(env) + 16);
      if (!line) die("out of memory", NULL);
      sprintf(line, "CALL: %s\nENV: %s\n", joined, env);
    } else {
      line = malloc(strlen(joined) + 2);
      if (!line) die("out of memory", NULL);
      sprintf(line, "%s\n", joined);
    }
    append_text(log_path, line);
  }
  if (marker_path) append_text(marker_path, "");

  for (size_t i = 0; i < rule_count; i++) {
    if (!glob_match(rules[i].glob, joined)) continue;
    if (rules[i].sleep > 0) pause_seconds(rules[i].sleep);
    copy_file(rules[i].out, stdout);
    copy_file(rules[i].err, stderr);
    return rules[i].code;
  }
  if (!forward_path) die("no rule matched and nothing to forward to", joined);
  forward_call(args, nargs);
  return FAIL_CODE;
}

#ifdef _WIN32
/* The original command line with only the first token replaced, so no argument is quoted again. */
static void forward_call(char **args, int nargs) {
  (void)args;
  (void)nargs;
  const wchar_t *line = GetCommandLineW();
  if (*line == L'"') {
    line++;
    while (*line && *line != L'"') line++;
    if (*line) line++;
  } else {
    while (*line && *line != L' ' && *line != L'\t') line++;
  }
  wchar_t *program = to_wide(forward_path);
  size_t cap = wcslen(program) + wcslen(line) + 4;
  wchar_t *cmd = malloc(cap * sizeof(wchar_t));
  if (!cmd) die("out of memory", NULL);
  swprintf(cmd, cap, L"\"%ls\"%ls", program, line);
  STARTUPINFOW si;
  PROCESS_INFORMATION pi;
  memset(&si, 0, sizeof si);
  si.cb = sizeof si;
  si.dwFlags = STARTF_USESTDHANDLES;
  si.hStdInput = GetStdHandle(STD_INPUT_HANDLE);
  si.hStdOutput = GetStdHandle(STD_OUTPUT_HANDLE);
  si.hStdError = GetStdHandle(STD_ERROR_HANDLE);
  if (!CreateProcessW(program, cmd, NULL, NULL, TRUE, 0, NULL, NULL, &si, &pi)) die("cannot start", forward_path);
  WaitForSingleObject(pi.hProcess, INFINITE);
  DWORD code = FAIL_CODE;
  GetExitCodeProcess(pi.hProcess, &code);
  exit((int)code);
}
#else
static void forward_call(char **args, int nargs) {
  char **argv = malloc((size_t)(nargs + 1) * sizeof(char *));
  if (!argv) die("out of memory", NULL);
  memcpy(argv, args, (size_t)nargs * sizeof(char *));
  argv[0] = (char *)forward_path;
  argv[nargs] = NULL;
  execv(forward_path, argv);
  die("cannot start", forward_path);
}
#endif
