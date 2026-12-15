@echo off
rem Abre o app Repara ai no Microsoft Edge, no tamanho de um celular, para testar as telas.
cd /d "%~dp0"
rem Usa o Flutter instalado na pasta do usuario quando ele nao esta no PATH.
where flutter >nul 2>nul || set "PATH=%USERPROFILE%\flutter-sdk\bin;%PATH%"
set "CONFIG="
if exist config.json set "CONFIG=--dart-define-from-file=config.json"
if not exist config.json echo Sem config.json: o app abre no modo demonstracao.
echo Preparando o projeto: cria as pastas que faltam para Android e Web...
call flutter create --platforms=android,web --project-name repara_ai .
if errorlevel 1 goto erro
echo.
echo Abrindo o app no Edge. Na primeira vez pode levar 1 ou 2 minutos.
echo Deixe esta janela e a do Edge abertas enquanto a Claudete testa.
call flutter run -d edge -t test_driver/app.dart %CONFIG%
goto fim
:erro
echo.
echo Algo deu errado. Copie a mensagem acima e mande para a Claudete.
:fim
pause
