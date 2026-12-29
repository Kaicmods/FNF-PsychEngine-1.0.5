addSetting({save = "brilho", name = "Brilho na tela", description = "Mostra o aviso de brilho.", type = "bool", value = true})

function onCreate()
    if getModSetting('brilho') then
        debugPrint('brilho ligado')
    end
end
