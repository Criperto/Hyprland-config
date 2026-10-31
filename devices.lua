-- =============================================================================
-- DISPOSITIVOS Y PERIFÉRICOS BASE
-- =============================================================================
-- Las configuraciones específicas de cada máquina (dispositivos Bluetooth
-- personales, ratones con botones propietarios, scripts locales, etc.)
-- deben definirse en 'devices.local.lua' (ignorado por Git).

-- Cargar configuración local del equipo si existe
pcall(require, "devices.local")
