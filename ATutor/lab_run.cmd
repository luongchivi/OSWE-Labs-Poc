@echo off
rem Windows launcher for the ATutor OSWE lab. Runs lab_run.ps1 without
rem requiring a permanent change to the machine's PowerShell execution policy.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0lab_run.ps1" %*
