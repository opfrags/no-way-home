// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

using UnrealBuildTool;
using System.Collections.Generic;

public class NoWayHomeEditorTarget : TargetRules
{
	public NoWayHomeEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.V5;
		IncludeOrderVersion = EngineIncludeOrderVersion.Unreal5_4;
		CppStandard = CppStandardVersion.Cpp20;
		ExtraModuleNames.Add("NoWayHome");
	}
}
