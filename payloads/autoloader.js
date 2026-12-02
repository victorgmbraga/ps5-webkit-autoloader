// PS5 WebKit Autoloader: homescreen orchestrator.
//
// 1. Checks if the process is already jailbroken (uid 0).
// 2. Runs Wobkot Relapse.  The exploit embeds the kstuff-ng launcher, which
//    spawns kstuff.ng natively; no ELF is sent over a socket.

const NR = { GETUID: 24 };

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

  const jb = await isJailbroken(api);
  if (jb) {
    await api.log("[+] Process is already jailbroken (uid 0). Skipping kernel exploit.", "success");
    return;
  }

  const choice = selectExploit(api);
  await api.log(`[*] Auto-dispatch: selected ${choice.file} (${choice.reason})`, "info");

  const exploitCode = await fetchText(choice.file, choice.fallback);
  const exploitResult = await api.executePayload(exploitCode, choice.args || []);
  if (exploitResult && exploitResult.failed)
    throw new Error(choice.file + " failed; refusing to continue");

  await api.log("[+] kstuff-ng launcher embedded; exploit handoff complete.", "success");
};
