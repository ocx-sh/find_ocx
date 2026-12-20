/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 The OCX Authors */

/* LD_PRELOAD library of the module update rollback cases: rename() fails for the paths FAIL_NEW (target suffix) and
   FAIL_OLD (source substring) name. No file mode makes rename() fail for the owner on Linux. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
static int ends(const char*s,const char*e){size_t a=strlen(s),b=strlen(e);return a>=b&&!strcmp(s+a-b,e);}
static int bad(const char*o,const char*n){
  const char*pat=getenv("FAIL_NEW"); const char*pat2=getenv("FAIL_OLD");
  if(pat&&ends(n,pat))return 1; if(pat2&&strstr(o,pat2))return 1; return 0;}
int rename(const char*o,const char*n){ static int(*r)(const char*,const char*); if(!r)r=dlsym(RTLD_NEXT,"rename");
  if(bad(o,n)){errno=EACCES;return -1;} return r(o,n);}
int renameat(int a,const char*o,int b,const char*n){ static int(*r)(int,const char*,int,const char*); if(!r)r=dlsym(RTLD_NEXT,"renameat");
  if(bad(o,n)){errno=EACCES;return -1;} return r(a,o,b,n);}
