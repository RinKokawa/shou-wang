local P = {hints=true, stick=true}
local file = 'menu-settings-v1.txt'
function P.load()
    local data = love.filesystem.getInfo(file, 'file') and love.filesystem.read(file)
    if type(data)=='string' then
        local h,s=data:match('^([01])([01])$')
        if h then P.hints=h=='1'; P.stick=s=='1' end
    end
end
function P.toggle(key)
    assert(key=='hints' or key=='stick')
    local old=P[key]; P[key]=not old
    local ok,err=love.filesystem.write(file,(P.hints and '1' or '0')..(P.stick and '1' or '0'))
    if not ok then P[key]=old; print('Cannot save settings: '..tostring(err)) end
    return ok
end
return P
