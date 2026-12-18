// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

using UnrealBuildTool;

public class NoWayHome : ModuleRules
{
	public NoWayHome(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
		CppStandard = CppStandardVersion.Cpp20;
		bUseUnity = true;

		PublicDependencyModuleNames.AddRange(new string[]
		{
			"Core",
			"CoreUObject",
			"Engine",
			"InputCore",
			"EnhancedInput",
			"ChaosVehicles",
			"MotionWarping",
			"UMG",
			"Slate",
			"SlateCore",
			"Niagara",
			"AIModule",
			"NavigationSystem",
			"Json",
			"JsonUtilities"
		});

		PrivateDependencyModuleNames.AddRange(new string[]
		{
			"PhysicsCore",
			"Chaos",
			"RenderCore",
			"RHI",
			"CommonUI",
			"GameplayTags"
		});
	}
}
