@echo off
setlocal
call "%~dp0build.cmd" -Mode release %*
exit /b %ERRORLEVEL%
