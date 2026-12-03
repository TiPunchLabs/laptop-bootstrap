# keepassxc

Install [KeePassXC](https://keepassxc.org/) from the upstream Launchpad PPA
`ppa:phoerious/keepassxc` instead of Ubuntu `universe`, so the package follows
upstream releases through the normal playbook run.

## What it does

1. Key: `apt_keyring` fetches the PPA key from `keyserver.ubuntu.com` and keeps only
   fingerprint `D89C66D0E31FEA2874EBD20561922AB60068FCD6` in `/etc/apt/keyrings/keepassxc.gpg`.
2. Source: `deb822_repository` writes `/etc/apt/sources.list.d/keepassxc.sources`
   (`suites` = `ansible_facts['distribution_release']`, component `main`).
3. Transition: if `keepassxc-full` or `keepassxc-minimal` is installed (Ubuntu 26.04
   resolute, where `keepassxc` is only a transitional package), one
   `apt-get install keepassxc keepassxc-full- keepassxc-minimal-` swaps them.
4. Install: `keepassxc` with `state: latest`.

## Upgrade policy

`state: latest` is deliberate (owner decision 2026-11-20): every run of the
`keepassxc` tag, and every full untagged run, upgrades `keepassxc` to the newest
build the PPA publishes. This is how the host follows upstream releases; it also
upgrades a plain Ubuntu `keepassxc` (noble) to the PPA build on the first run.
To freeze a version, pin it with an apt preference or switch the task to
`state: present`.

Why step 3 exists: the Ubuntu split packages declare an unversioned
`Replaces: keepassxc`, so installing the PPA `keepassxc` next to them leaves the
Ubuntu binary in place while dpkg reports the PPA version. Removing the split
package alone pulls in `keepassxc-minimal`, which has the same problem.

No apt pin: the PPA version (`2.8.0-1ppa1~<series>1`) is higher than Ubuntu's.
A future Ubuntu `2.8.0+dfsg-1` would compare higher than the PPA build and apt
would then switch back to Ubuntu's package; add a pin only if that is unwanted.

User data (`~/.config/keepassxc`, databases) is never touched. Back up your
`.kdbx` before the first 2.8 launch: 2.8 writes a new UUID into the database
public metadata on first open (Polkit Quick Unlock).

## Usage

```bash
make play-keepassxc   # = ansible-playbook ... --tags keepassxc
```

The role is Ubuntu-only (asserted). It also runs in a full, untagged run.

## Rollback

1. Disable the role first (required), otherwise the next full run recreates the
   source and upgrades back to the PPA: remove the `Install KeePassXC from the
   upstream PPA` include from `roles/bootstrap/tasks/main.yml`.
2. Remove the source and key, refresh apt:

```bash
sudo rm /etc/apt/sources.list.d/keepassxc.sources /etc/apt/keyrings/keepassxc.gpg
sudo apt-get update
```

3. Downgrade to the Ubuntu packages, by series.

```bash
# Ubuntu 24.04 noble (verified on the smoke VM)
sudo apt-get install --allow-downgrades keepassxc=2.7.6+dfsg.1-1build3

# Ubuntu 26.04 resolute (not executed yet)
sudo apt-get install --allow-downgrades keepassxc-full=2.7.10+dfsg1-2ubuntu1 keepassxc=2.7.10+dfsg1-2ubuntu1
```

4. Optional, additional: put `keepassxc` back in `bootstrap_packages`
   (`roles/bootstrap/vars/main/essentials.yml`) so the distro package is managed
   by the base package task again. This alone does not stop the PPA from
   returning.
