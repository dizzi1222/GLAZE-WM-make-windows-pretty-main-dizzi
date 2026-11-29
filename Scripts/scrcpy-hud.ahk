#Requires AutoHotkey v2.0
#SingleInstance Force
; =====================================================================
;  HUD de atajos de scrcpy
;   F1         muestra / oculta el panel (solo con scrcpy al frente)
;   Se oculta solo al cambiar de ventana. No roba foco ni recibe clics.
;   Salir: icono de la bandeja > Exit
;  MOD = Alt izquierdo o Ctrl derecho (--shortcut-mod=lalt,rctrl)
; =====================================================================

SCRCPY := "ahk_exe scrcpy-real.exe"
hud := 0
prueba := A_Args.Length && A_Args[1] = "--prueba"

if prueba {
    Mostrar(0, 0, A_ScreenWidth, A_ScreenHeight)
    SetTimer(() => ExitApp(), -8000)
    return
}

SetTimer(OcultarSiPierdeFoco, 300)

#HotIf WinActive("ahk_exe scrcpy-real.exe")
F1:: Alternar()
#HotIf

Alternar() {
    global hud
    if hud {
        Ocultar()
        return
    }
    try {
        WinGetPos(&x, &y, &w, &h, SCRCPY)
        Mostrar(x, y, w, h)
    }
}

Ocultar() {
    global hud
    if hud {
        hud.Destroy()
        hud := 0
    }
}

OcultarSiPierdeFoco() {
    if hud && !WinActive(SCRCPY)
        Ocultar()
}

Mostrar(x, y, w, h) {
    global hud
    ; +E0x20 = deja pasar clics, +E0x08000000 = no activa la ventana
    hud := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x20 +E0x08000000", "scrcpy HUD")
    hud.BackColor := "14161B"
    hud.MarginX := 28, hud.MarginY := 22

    hud.SetFont("s" Fs(17) " w700 cFFFFFF", "Segoe UI")
    hud.AddText("xm ym w1100", "Atajos de scrcpy")
    hud.SetFont("s" Fs(11) " w400 c9AA4B2")
    hud.AddText("xm y+2 w1100", "MOD = Alt izquierdo o Ctrl derecho   ·   F1 cierra este panel")

    izquierda := [
        ["Teléfono", [
            ["MOD + H", "Inicio"],
            ["MOD + B", "Atrás"],
            ["MOD + M", "Menú (Recientes en tu Redmi)"],
            ["MOD + S", "Apps recientes"],
            ["MOD + ↑ / ↓", "Volumen"],
            ["MOD + P", "Botón de encendido"],
            ["MOD + N", "Abrir notificaciones"],
            ["MOD + Mayús + N", "Cerrar notificaciones"]]],
        ["Pantalla del móvil", [
            ["MOD + O", "Apagarla (sigue transmitiendo)"],
            ["MOD + Mayús + O", "Encenderla"],
            ["Ctrl der + R", "Girar el teléfono"]]]]
    derecha := [
        ["Ventana", [
            ["F11 / MOD + F", "Pantalla completa"],
            ["MOD + ← / →", "Rotar solo la imagen"],
            ["MOD + Z", "Pausar o reanudar imagen"],
            ["MOD + Mayús + R", "Reiniciar el vídeo"],
            ["MOD + Q", "Cerrar scrcpy"]]],
        ["Texto y teclado", [
            ["MOD + C / X", "Copiar / cortar en el móvil"],
            ["MOD + V", "Pegar desde el PC"],
            ["MOD + Mayús + V", "Pegar escribiendo tecla a tecla"],
            ["MOD + K", "Distribución del teclado"]]],
        ["Ratón", [
            ["Clic en la ventana", "Capturar el ratón"],
            ["Alt izq / Windows", "Soltarlo"]]]]

    top := 106
    finIzq := Columna(izquierda, 28, top)
    finDer := Columna(derecha, 590, top)

    hud.SetFont("s" Fs(10) " w400 cE0B15A")
    hud.AddText("x28 y" Max(finIzq, finDer) + 14 " w1100",
        "Alt + R abre Radeon: para girar usa Ctrl derecho.  Alt + Q lo convierte PowerToys en Alt + F4 (también cierra).")

    hud.Show("Hide AutoSize")
    hud.GetPos(, , &gw, &gh)
    hud.Show("NoActivate x" Round(x + (w - gw) / 2) " y" Round(y + (h - gh) / 2))
    WinSetTransparent(232, hud.Hwnd)
}

Columna(grupos, x, y) {
    for grupo in grupos {
        hud.SetFont("s" Fs(11) " w700 c6FB1FF", "Segoe UI")
        hud.AddText("x" x " y" y " w460", grupo[1])
        y += 28
        for fila in grupo[2] {
            hud.SetFont("s" Fs(11) " w600 cFFFFFF", "Consolas")
            hud.AddText("x" x " y" y " w225", fila[1])
            hud.SetFont("s" Fs(11) " w400 cC9D1DC", "Segoe UI")
            hud.AddText("x" x + 232 " y" y - 1 " w310", fila[2])
            y += 27
        }
        y += 14
    }
    return y
}

; tamano de letra independiente del escalado de Windows
Fs(n) => Round(n * 96 / A_ScreenDPI * 1.12, 1)
