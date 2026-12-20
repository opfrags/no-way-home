"""
init_unreal.py — Auto-loaded by Unreal Engine 5.4/5.5 PythonScriptPlugin on project open.
Adds a one-click menu item under Tools -> 'AMA2K Fest: Build Playable Scene'
and automatically runs the scene builder on first launch if the map has not been built yet.
"""

import unreal
import Build_AMA2K_PlayableScene


def _register_menu():
    menus = unreal.ToolMenus.get()
    main_menu = menus.find_menu("LevelEditor.MainMenu.Tools")
    if not main_menu:
        return
    entry = unreal.ToolMenuEntry(
        name="AMA2KBuildPlayableScene",
        type=unreal.MultiBlockType.MENU_ENTRY,
    )
    entry.set_label("AMA2K Fest: Build Playable Scene")
    entry.set_tool_tip(
        "Import all V16 FBX characters, 24fps walk/talk animations, props, textures, and Harare Old Hararians stage into L_AMA2K_Fest_Harare."
    )
    entry.set_string_command(
        unreal.ToolMenuStringCommandType.PYTHON,
        "",
        "import Build_AMA2K_PlayableScene; Build_AMA2K_PlayableScene.build_playable_scene()",
    )
    main_menu.add_menu_entry("Python", entry)
    menus.refresh_all_widgets()


_register_menu()

if not unreal.EditorAssetLibrary.does_asset_exist("/Game/Maps/L_AMA2K_Fest_Harare"):
    unreal.log("[AMA2K] First-time launch detected — building L_AMA2K_Fest_Harare automatically...")
    Build_AMA2K_PlayableScene.build_playable_scene()
