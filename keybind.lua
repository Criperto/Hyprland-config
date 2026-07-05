local prog    = require("programs")
local mainMod = "SUPER"

-- =============================================================================
-- 1. APLICACIONES DE USUARIO GENÉRICAS
-- =============================================================================

--Title: common.categories.apps

--Name: "config.shortcuts.terminal"
hl.bind(mainMod .. " + RETURN",         hl.dsp.exec_cmd(prog.terminal))
--Name: "config.shortcuts.filemanager"
hl.bind(mainMod .. " + E",              hl.dsp.exec_cmd(prog.fileManager))
--Name: "config.shortcuts.browser"
hl.bind(mainMod .. " + Z",             hl.dsp.exec_cmd(prog.browser))
--Name: "config.shortcuts.taskmanager"
hl.bind("CTRL + SHIFT + Escape",        hl.dsp.exec_cmd(prog.taskManager))

-- Teclas de hardware / XF86
--Name: "config.shortcuts.calculator"
hl.bind("XF86Calculator", hl.dsp.exec_cmd(prog.calculator))
--Name: "config.shortcuts.explorer"
hl.bind("XF86Explorer",   hl.dsp.exec_cmd(prog.fileManager .. " ~/"))
-- hl.bind("XF86HomePage", hl.dsp.exec_cmd(prog.homePage))  -- no definido
--Name: "config.shortcuts.mail"
hl.bind("XF86Mail",       hl.dsp.exec_cmd(prog.mail))
--Name: "config.shortcuts.tools"
hl.bind("XF86Tools",      hl.dsp.exec_cmd(prog.tools))
