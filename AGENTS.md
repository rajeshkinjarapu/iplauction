---
description: IPL Auction workspace deployment and communication rules
---

# IPL Auction — Rule Book

## 1. Command Delivery Format (Mandatory)
Whenever providing deployment, update, or restart commands for this project, **always** split them into **two clearly labeled sections** so the user never mixes up Windows PowerShell and Linux SSH:

### Part 1: Git Commands (`PS D:\IPL-Auction>` — Windows PowerShell)
- Always use PowerShell-safe syntax (no `&&` or `||` in PowerShell 5.1).
- Explicitly show whether the changes are already pushed or give the exact commands:
  ```powershell
  git add -A
  git commit -m "<short message>"
  git push origin main
  ```

### Part 2: VPS Command (`PS D:\IPL-Auction>` — Single Command Starting with `ssh root@66.116.252.191`)
- **NO Step A / Step B / Step C.** Always give **one single copy-paste command** that **starts directly with `ssh root@66.116.252.191`** (run from `PS D:\IPL-Auction>` in Windows PowerShell 5.1) — so the user only enters their SSH password once!
- Do **not** lead with `scp` commands; perform the update (`curl` from `main` / `git pull`), `node -c` syntax check, `pm2 restart cricket-auction`, and `pm2 status cricket-auction` inside the single `ssh root@66.116.252.191 "..."` command.
- Keep it compatible with PowerShell 5.1 (no `&&` or `||` outside the remote double-quoted `ssh "..."` string).
- Only use raw `root@jyschool:~#` bash syntax if the user explicitly says they are already inside SSH — and never wrap pasted bash commands in outer quotes.
- Note: Do **not** use interactive bash `!!` inside double quotes.

## 2. Server Reference Details
- **Host / IP:** `66.116.252.191`
- **SSH User:** `root`
- **App URL / Port:** `http://66.116.252.191:20100`
- **Remote Directory:** `/root/cricket-auction`
- **PM2 Process Name:** `cricket-auction`
- **Database File (DO NOT overwrite/delete):** `/root/cricket-auction/data/auction_db.json`
- **GitHub Repo:** `https://github.com/rajeshkinjarapu/iplauction.git` (`main`)

## 3. Safety & Secrets
- **Never** print raw environment secret values from `pm2 env` (remember `pm2 env` formats lines as `KEY: VALUE`, not `KEY=VALUE`).
- **Never** deploy or restart the live VPS server while a live auction is running without confirming first.
- **Flutter-only changes (`flutter_app/lib/**`)** ship automatically via GitHub Actions Shorebird OTA Patch — explicitly state when a VPS restart is **not** needed.

## 4. Language Preference
- Respond clearly and concisely in **Telugu (తెలుగు)** when the user communicates in Telugu or Tenglish.
