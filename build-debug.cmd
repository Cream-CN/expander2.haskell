@echo off
setlocal
call "%~dp0build.cmd" -Mode debug %*
exit /b %ERRORLEVEL%
