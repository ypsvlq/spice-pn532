spice-pn532
===========

Scan FeliCa cards (Amusement IC etc.) with PN532 over serial. The latest
version will be available from https://github.com/ypsvlq/spice-pn532

PN532 modules with built-in USB serial are cheaply available on AliExpress,
search for "pn532 v2.0".

For systems without Windows Update, the CH340 USB serial driver can be
downloaded from https://www.wch-ic.com/downloads/CH341SER_EXE.html

Usage:

 - Set API port and password in spicecfg
 - Run `start C:\<path>\pn532.exe 127.0.0.1 <port> <password>` in gamestart.bat

For 2P support (or systems with other serial devices), ports can be specified:

  `start pn532.exe 127.0.0.1 1234 password pn532_uart:COM1 pn532_uart:COM2`
