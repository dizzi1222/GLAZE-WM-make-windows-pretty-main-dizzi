# Raycast (Windows): extensiones y restauración

Versión al hacer esta lista: **2.14.1** (2026-11-29).

## Extensiones instaladas

Se buscan en el Store de Raycast por nombre y autor.

| Extensión | Nombre interno | Autor |
|---|---|---|
| Flameshot | `flameshot` | muhammadrizo |
| Lemniscate \| System Monitor | `lemniscate-system-monitor` | zhassulan_abdrakhmanov |
| Port Manager | `ports` | dleteliers_ |
| Font Awesome | `font-awesome` | dutzi |
| ScreenOCR | `screenocr` | huzef44 |
| Windows Screenshot | `windows-screenshot` | afaan_mushtaq |

## Copia completa (NO subir a este repo, es público)

El `.rayconfig` de Raycast incluye todo, también historial del portapapeles, chats de IA,
notas, snippets y servidores MCP. Al exportar no se puede excluir nada; las categorías
solo se eligen al importar.

1. Exportar: abrir Raycast → `Export Settings & Data` → poner una contraseña larga.
2. Guardarlo en una carpeta privada, fuera de este repo.
3. Restaurar: `Import Settings & Data` → elegir el `.rayconfig` y las categorías.

Las bases de `%LOCALAPPDATA%\Raycast` están cifradas: copiarlas a mano no garantiza poder
restaurarlas en otro PC.
