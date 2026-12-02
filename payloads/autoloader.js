// PS5 WebKit Autoloader: unified orchestrator.
//
// 1. Checks if the process is already jailbroken (uid 0).
// 2. Selects Wobkot Relapse.
// 3. Runs Wobkot Relapse.  The exploit embeds the kstuff-ng launcher,
//    which spawns kstuff.ng natively; no ELF is sent over a socket.
// 4. The PC-host setup page passes an installer ELF in api.args.  In that one
//    legacy path, autoload.js is executed after elfldr comes up, exactly like
//    the old setup flow.  Homescreen pages have no args and stop after the
//    exploit.

const NR = { SOCKET: 0x61, CONNECT: 0x62, CLOSE: 6, GETUID: 24 };

function failed(val) {
  return (val.low | 0) === -1;
}

async function isElfldrRunning(api) {
  let fd = -1;
  try {
    const addr = api.p.malloc(16, 1);
    for (let i = 0; i < 16; i++) api.p.write1(addr.add32(i), 0);
    // sockaddr_in: length 16, AF_INET (2), port 9021 (0x233d), 127.0.0.1
    [16, 2, 0x23, 0x3d, 127, 0, 0, 1].forEach((v, i) => api.p.write1(addr.add32(i), v));

    const socket = await api.chain.syscall(NR.SOCKET, 2, 1, 0);
    if (failed(socket)) return false;
    fd = socket.low | 0;

    const connected = await api.chain.syscall(NR.CONNECT, fd, addr, 16);
    return (connected.low | 0) === 0;
  } catch {
    return false;
  } finally {
    if (fd >= 0) {
      try { await api.chain.syscall(NR.CLOSE, fd); } catch {}
    }
  }
}

async function isJailbroken(api) {
  try {
    const uid = await api.chain.syscall(NR.GETUID);
    return (uid.low | 0) === 0;
  } catch {
    return false;
  }
}

function selectExploit(api) {
  // Poops is no longer packaged. Wobkot Relapse is the only exploit chain.
  return {
    file: "payloads/relapse.js",
    fallback: "relapse.js",
    args: [],
    reason: "Wobkot Relapse",
  };
}

async function fetchText(primary, fallback) {
  try {
    const res = await fetch(primary);
    if (res.ok) return await res.text();
  } catch (e) {}
  if (fallback) {
    const res2 = await fetch(fallback);
    if (res2.ok) return await res2.text();
  }
  throw new Error("Could not load " + primary);
}

return async function (api) {
  await api.log("[*] WebKit Autoloader initialized", "info");

  const installerName = api && Array.isArray(api.args) && api.args[0]
    ? String(api.args[0]) : null;
  const installerMode = !!installerName;

  // Homescreen pages embed the launcher in the exploit and never open 9021.
  // The PC host setup page still uses elfldr to deliver the installer ELF.
  if (installerMode) {
    const elfldrActive = await isElfldrRunning(api);
    if (elfldrActive) {
      await api.log("[+] ELF loader is already active on 127.0.0.1:9021. Skipping kernel exploit and installer handoff.", "success");
      return;
    }
    await api.log("[*] No active ELF loader on 9021.", "info");
  } else {
    await api.log("[*] Embedded kstuff-ng launcher mode; no payload socket.", "info");
  }

  const jb = await isJailbroken(api);
  if (jb) {
    await api.log("[+] Process is already jailbroken (uid 0). Skipping kernel exploit.", "success");
    return;
  }

  const choice = selectExploit(api);
  await api.log(`[*] Auto-dispatch: selected ${choice.file} (${choice.reason})`, "info");

  const exploitCode = await fetchText(choice.file, choice.fallback);
  let autoloadCode = null;
  let elfBytes = null;

  if (installerMode) {
    autoloadCode = await fetchText("payloads/autoload.js", "autoload.js");
    await api.log(`[*] Pre-fetching installer ${installerName}...`, "info");
    try {
      const elfResp = await fetch(installerName);
      if (elfResp.ok) elfBytes = await elfResp.arrayBuffer();
    } catch (e) {}
  }

  const exploitResult = await api.executePayload(exploitCode, choice.args || []);
  if (exploitResult && exploitResult.failed)
    throw new Error(choice.file + " failed; refusing to continue");

  if (!installerMode) {
    await api.log("[+] kstuff-ng launcher embedded; exploit handoff complete.", "success");
    return;
  }

  await api.log(`[*] Staging and sending installer ${installerName}...`, "info");
  await api.executePayload(autoloadCode, [installerName, elfBytes]);
};
