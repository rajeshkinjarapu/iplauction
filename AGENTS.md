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

### Part 2: VPS Commands (`66.116.252.191` — Ubuntu / PM2)
- Always label **where** each command runs:
  - **`PS D:\IPL-Auction>` (Windows PowerShell):** `scp` uploads and `ssh root@66.116.252.191`.
  - **`root@jyschool:~#` (Inside VPS SSH — Linux bash):** `node -c`, `npm install --omit=dev`, `pm2 restart cricket-auction`, `pm2 status cricket-auction`.
  - Do **not** wrap pasted bash commands in outer quotes.
  - End with `exit` to return to PowerShell.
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
