fx_version 'cerulean'
game 'gta5'
name 'rsg-range'
author 'RexShack'
version '1.0.0'
repository 'https://github.com/Rexshack-FiveM/rsg-range'
description 'RSG shooting range for FiveM for GTA V Enhanced: challenges with medals, the test for the weapon licence, and matches for two players with an optional bet'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/places.lua' }
client_scripts { 'client/main.lua', 'client/targets.lua', 'client/gun.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/course.lua', 'server/main.lua', 'server/session.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'oxmysql' }
