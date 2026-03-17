# Bitwarden Keyring Wrapper (`bww.sh`)

`bww.sh` is a streamlined wrapper for the **Bitwarden CLI (`bw`)**. It eliminates the manual overhead of managing `BW_SESSION` environment variables by securely caching session tokens in the **Linux Kernel Keyring**.

## Why use `bww.sh`?

Normally, the Bitwarden CLI requires you to manually export a session token after unlocking (`export BW_SESSION="..."`). This token is often lost when you close your terminal session or switch windows. 

`bww.sh` solves this by providing:
* **Persistent Sessions**: Stores the token in the kernel, making it available across all terminal instances for the current user.
* **Automatic Expiry**: Sets a kernel-level timeout (default: 10 hours) so the token is wiped automatically from memory.
* **Seamless Integration**: Forwards all standard `bw` commands directly to the binary while injecting the session key.

---

## Prerequisites

To use this wrapper, ensure your system has the following:
1.  **Bitwarden CLI**: The `bw` binary must be installed and available in your `PATH`.
2.  **keyutils**: The `keyctl` utility must be installed (typically found in the `keyutils` package on most Linux distributions).

---

## How It Works

1.  **Binary Discovery**: The script identifies the location of the real `bw` binary, skipping itself to avoid infinite recursion.
2.  **Unlock Mode**: When `./bww.sh unlock` is called, it prompts for your master password. The resulting raw session token is "padded" into the user keyring (`@u`) using `keyctl`.
3.  **Execution Mode**: For any other command (e.g., `list`, `get`), the script "pipes" the token from the keyring into a local variable and exports it as `BW_SESSION` before running the command via `exec`.
4.  **Security**: The session token resides in **kernel memory** only. It is never written to a configuration file or the disk in plain text.

---

## Usage

### 1. Unlock the Vault
Run this once to authenticate and store your session in the keyring:
```bash
./bww.sh unlock
```

### 2. PATH Integration

You can optionally replace your system `bw` binary with `bww.sh` by copying it to a location in your `PATH`:

```bash
sudo cp bww.sh ~/.local/bin/bw
```

**Behavior**: Even when invoked as `bw`, the script delegates all commands to the actual `bw` binary. It:
- Discovers the real `bw` binary location (skipping itself to avoid recursion)
- In `unlock` mode: prompts for password and caches token in kernel keyring
- In `execution` mode: retrieves token from keyring, exports `BW_SESSION`, and executes the real `bw` command

---

## Post-Unlock Hooks

You can run custom scripts immediately after unlocking the Bitwarden vault. This is useful for:
- Synchronizing vault state with other services
- Pre-fetching specific items
- Logging or auditing unlock events

### How it works

After a successful unlock, `bww.sh` will:
1. Check if the directory `$HOME/.config/bww/postunlock.d` exists
2. If it exists, run all executable scripts found in that directory
3. Each script runs with `BW_SESSION` already set in the environment
4. Scripts are executed in alphabetical order (using `ls`)

### Creating a hook script

Example: Synchronize with a password database after unlock:

```bash
chmod +x "$HOME/.config/bww/postunlock.d/sync-database.sh"

cat > "$HOME/.config/bww/postunlock.d/sync-database.sh" 2>/dev/null << 'EOFSCRIPT'
#!/usr/bin/env bash

sync_pass "$BW_SESSION"  # Run your sync utility

echo "Vault synchronized!" >&2
EOFSCRIPT
```

### Best practices

- Keep hook scripts **fast**. They run after every unlock, so avoid slow operations like web requests.
- Scripts are **not atomic**. If a script fails, the session is still cached (errors are ignored).
- Avoid **network calls** unless absolutely necessary, as they add latency to your unlock workflow.
- Hook scripts run in the **current shell**, so variables set by previous hooks persist.
