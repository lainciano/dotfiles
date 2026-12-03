-- ~/.config/yazi/init.lua
-- Docs: https://yazi-rs.github.io/docs/dds/ e https://yazi-rs.github.io/docs/plugins/overview

-- Linemode "tamanho + data": tamanho legível e data curta (hora no ano corrente,
-- ano nos antigos). Ativado em yazi.toml; `m z` volta a ele depois de trocar.
function Linemode:size_and_mtime()
	local time = math.floor(self._file.cha.mtime or 0)
	if time == 0 then
		time = ""
	elseif os.date("%Y", time) == os.date("%Y") then
		time = os.date("%d %b %H:%M", time)
	else
		time = os.date("%d %b  %Y", time)
	end

	local size = self._file:size()
	return string.format("%s  %s", size and ya.readable_size(size) or "-", time)
end

-- Cabeçalho: usuário@máquina antes do caminho, como o prompt do shell.
Header:children_add(function()
	if ya.target_family() ~= "unix" then
		return ""
	end
	return ui.Span(ya.user_name() .. "@" .. ya.host_name() .. ":"):fg("blue")
end, 500, Header.LEFT)

-- Barra de status: dono:grupo do arquivo sob o cursor.
Status:children_add(function()
	local h = cx.active.current.hovered
	if not h or ya.target_family() ~= "unix" then
		return ""
	end
	return ui.Line {
		ui.Span(ya.user_name(h.cha.uid) or tostring(h.cha.uid)):fg("magenta"),
		":",
		ui.Span(ya.group_name(h.cha.gid) or tostring(h.cha.gid)):fg("magenta"),
		" ",
	}
end, 500, Status.RIGHT)

-- Barra de status: "ocultos" enquanto os arquivos ocultos estiverem visíveis
-- (tecla  .  alterna). Se esta versão do yazi não expuser a preferência, não
-- mostra nada e o resto segue igual.
Status:children_add(function()
	local ok, shown = pcall(function()
		return cx.active.pref.show_hidden
	end)
	if not ok or not shown then
		return ""
	end
	return ui.Line { ui.Span(" ocultos "):fg("black"):bg("yellow"), " " }
end, 400, Status.RIGHT)
