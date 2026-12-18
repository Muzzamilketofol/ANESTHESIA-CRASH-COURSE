@echo off
echo.
echo ==============================================
echo     Anesthesia Crash Course - Admin Tool
echo ==============================================
echo.
echo This script will permanently hard-delete any users
echo you have flagged as "hard_deleted" in the Admin Panel.
echo.
pause
node hard_delete_users.js
echo.
pause
