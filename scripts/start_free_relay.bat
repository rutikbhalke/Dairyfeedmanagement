@echo off
title DairyBook Free Local Relay (127.0.0.1:3456)
echo Starting DairyBook Free Local Messaging Script...
echo Keep this window open while using Direct Send.
node "%~dp0free_local_relay.js"
pause
