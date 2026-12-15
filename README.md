# QRCode for WOW
In game QRCode creator for World of Warcraft

## Special Thanks to `luaqrcode`

QRCode-Wow is based on <http://speedata.github.io/luaqrcode/>. 

## Usage

```
/qrcode                 open the QRCode window (run again to close)
/qrcode YOUR MESSAGE    open the window and generate a QR code for YOUR MESSAGE
```

In the window, type your text and press Enter (or click Generate). Use the
Resolution slider (or mouse wheel over it) to set the size of each QR module
in pixels; the setting is saved between sessions.

## Development

```
# unit tests (Lua 5.1 or LuaJIT)
lua5.1 ci/run.lua

# lint
luacheck .
```

