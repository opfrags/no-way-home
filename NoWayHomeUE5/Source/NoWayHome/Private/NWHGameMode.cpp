// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#include "NWHGameMode.h"
#include "Engine/World.h"
#include "NoWayHome.h"
#include "NWHPlayerCharacter.h"
#include "NWHHarareCrowdManager.h"
#include "NWHDistrictStreamer.h"
#include "NWHMissionManager.h"
#include "NWHGameInstance.h"
#include "EngineUtils.h"

ANWHGameMode::ANWHGameMode()
{
	DefaultPawnClass = ANWHPlayerCharacter::StaticClass();
	CrowdManagerClass = ANWHHarareCrowdManager::StaticClass();
	DistrictStreamerClass = ANWHDistrictStreamer::StaticClass();
	MissionManagerClass = ANWHMissionManager::StaticClass();
}

void ANWHGameMode::StartPlay()
{
	SpawnCoreHarareSystems();
	Super::StartPlay();

	if (UNWHGameInstance* GI = GetGameInstance<UNWHGameInstance>())
	{
		if (DistrictStreamer)
		{
			DistrictStreamer->ActivateDistrict(GI->CurrentDistrict);
		}
		if (CrowdManager)
		{
			CrowdManager->RotateAndPopulateDistrict(GI->CurrentDistrict);
		}
		if (MissionManager && !GI->ActiveMissionId.IsNone())
		{
			MissionManager->StartMissionById(GI->ActiveMissionId);
		}
	}
}

void ANWHGameMode::SpawnCoreHarareSystems()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}

	FActorSpawnParameters SpawnParams;
	SpawnParams.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;

	for (TActorIterator<ANWHDistrictStreamer> It(World); It; ++It)
	{
		DistrictStreamer = *It;
		break;
	}
	if (!DistrictStreamer && DistrictStreamerClass)
	{
		DistrictStreamer = World->SpawnActor<ANWHDistrictStreamer>(DistrictStreamerClass, FTransform::Identity, SpawnParams);
	}

	for (TActorIterator<ANWHHarareCrowdManager> It(World); It; ++It)
	{
		CrowdManager = *It;
		break;
	}
	if (!CrowdManager && CrowdManagerClass)
	{
		CrowdManager = World->SpawnActor<ANWHHarareCrowdManager>(CrowdManagerClass, FTransform::Identity, SpawnParams);
	}

	for (TActorIterator<ANWHMissionManager> It(World); It; ++It)
	{
		MissionManager = *It;
		break;
	}
	if (!MissionManager && MissionManagerClass)
	{
		MissionManager = World->SpawnActor<ANWHMissionManager>(MissionManagerClass, FTransform::Identity, SpawnParams);
	}

	UE_LOG(LogNoWayHome, Log, TEXT("ANWHGameMode: Core Harare systems online (DistrictStreamer=%s, CrowdManager=%s, MissionManager=%s)"),
		DistrictStreamer ? TEXT("OK") : TEXT("NULL"),
		CrowdManager ? TEXT("OK") : TEXT("NULL"),
		MissionManager ? TEXT("OK") : TEXT("NULL"));
}
