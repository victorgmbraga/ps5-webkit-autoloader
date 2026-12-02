/*
 * One-shot kstuff-ng launcher.
 *
 * Copyright (C) 2024 John Törnblom
 * Copyright (C) 2026 itsPLK
 *
 * This program is free software; you can redistribute it and/or modify it
 * under the terms of the GNU General Public License as published by the
 * Free Software Foundation; either version 3, or (at your option) any
 * later version.
 */

#include <signal.h>
#include <stdio.h>

#include <ps5/kernel.h>

#include "asset.h"
#include "elfldr.h"
#include "log.h"
#include "pt.h"

INCASSET(kstuff_elf, "kstuff.elf");

static char* const argv[] = {"kstuff.elf", 0};

/**
 * Runs inside SceRedisServer. Spawns the embedded kstuff-ng ELF in a fresh
 * process and returns, so kexp/Wobkot can finish normally. No listener.
 **/
int main(void) {
  pid_t mypid = getpid();
  uint8_t caps[16];
  uint64_t authid;
  intptr_t vnode;
  int ret;

  LOG_PUTS("Launching kstuff.ng...");

  if(elfldr_sanity_check(kstuff_elf, kstuff_elf_size)) {
    LOG_PUTS("kstuff.elf is corrupted");
    return -1;
  }

  // backup my privileges
  if(!(vnode=kernel_get_proc_rootdir(mypid))) {
    LOG_PUTS("kernel_get_proc_rootdir failed");
    return -1;
  }
  if(kernel_get_ucred_caps(mypid, caps)) {
    LOG_PUTS("kernel_get_ucred_caps failed");
    return -1;
  }
  if(!(authid=kernel_get_ucred_authid(mypid))) {
    LOG_PUTS("kernel_get_ucred_authid failed");
    return -1;
  }

  if(elfldr_raise_privileges(mypid)) {
    LOG_PUTS("Unable to raise privileges");
    ret = -1;
  } else if(elfldr_find_pid("kstuff.elf") > 0) {
    // Check after raising privileges so KERN_PROC_ALL can see unjailed
    // processes outside SceRedisServer's jail.
    LOG_PUTS("kstuff.ng is already running");
    ret = 0;
  } else {
    signal(SIGCHLD, SIG_IGN);
    ret = elfldr_spawn(-1, argv, kstuff_elf, kstuff_elf_size);
  }

  // restore my privileges
  if(kernel_set_proc_jaildir(mypid, vnode)) {
    LOG_PUTS("kernel_set_proc_jaildir failed");
    ret = -1;
  }
  if(kernel_set_proc_rootdir(mypid, vnode)) {
    LOG_PUTS("kernel_set_proc_rootdir failed");
    ret = -1;
  }
  if(kernel_set_ucred_caps(mypid, caps)) {
    LOG_PUTS("kernel_set_ucred_caps failed");
    ret = -1;
  }
  if(kernel_set_ucred_authid(mypid, authid)) {
    LOG_PUTS("kernel_set_ucred_authid failed");
    ret = -1;
  }

  return ret < 0 ? -1 : 0;
}
