# Use My PC From Anywhere

A simple, free setup for using my PC from a phone or tablet, from anywhere in the world.

## The stack

- **Tailscale** — private networking without port forwarding
- **SSH** — remote shell access
- **tmux** — keeps sessions alive after disconnects
- **tmux-resurrect** — manual save/restore for tmux sessions
- **tmux-continuum** — automatic tmux session backups and restore on launch

## Links

- Tailscale: https://tailscale.com/
- OpenSSH: https://www.openssh.com/
- tmux: https://github.com/tmux/tmux
- TPM (tmux plugin manager): https://github.com/tmux-plugins/tpm
- tmux-resurrect: https://github.com/tmux-plugins/tmux-resurrect
- tmux-continuum: https://github.com/tmux-plugins/tmux-continuum

## Quick setup (recommended)

Run the setup script on your PC — it installs everything and configures tmux for you:

```bash
git clone https://github.com/mchalszczepan-png/pc-from-anywhere.git
cd pc-from-anywhere
chmod +x setup.sh
./setup.sh
```

The script installs Tailscale, OpenSSH, tmux, and TPM, then writes your tmux config with resurrect + continuum enabled. It also prints your Tailscale IP at the end so you know what to connect to from your phone.

Supported distros: Ubuntu/Debian, Fedora, Arch (and derivatives). For anything else, follow the manual steps below.

## Manual setup

If you'd rather do it by hand, or the script doesn't support your distro:

1. Install and sign into Tailscale on both the PC and the phone/tablet.
2. Connect to the PC over its Tailscale IP.
3. Start an SSH session from the phone/tablet.
4. Run your work inside `tmux` so the session survives disconnects.
5. Use `tmux-resurrect` and `tmux-continuum` so your layout comes back after a reboot.

## My tmux setup

In my setup, tmux uses:

- **Prefix:** `Ctrl+Space`
- **Save session:** `Prefix + Ctrl+s`
- **Restore session:** `Prefix + Ctrl+r`

That gives me persistent terminal sessions even when the machine reboots.

## Example tmux plugins

Add these to your `tmux.conf` if you want the same behavior:

```tmux
set -g @plugin 'tmux-plugins/tpm'
set -g @plugin 'tmux-plugins/tmux-resurrect'
set -g @plugin 'tmux-plugins/tmux-continuum'
set -g @continuum-restore 'on'
set -g @continuum-save-interval '15'
```

Then install the plugins from inside tmux:

```bash
prefix + I
```

## Recommended workflow

- Use a phone SSH app like **Blink Shell**, **Termius**, **JuiceSSH**, or **Termux**
- SSH into the PC using the Tailscale IP
- Attach to your tmux session:

```bash
tmux attach -t work
```

If the session does not exist yet:

```bash
tmux new -s work
```

## Security notes

- Tailscale keeps the machine private on your tailnet
- No public port forwarding is needed
- Only allow SSH from your Tailscale subnet if you use a firewall

## Why I made this

This is my personal, lightweight way to turn a PC into something I can use from my phone or tablet without paying for a remote desktop service.

Free, private, and terminal-first.
