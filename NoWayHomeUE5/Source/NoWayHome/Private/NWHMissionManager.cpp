// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#include "NWHMissionManager.h"
#include "NoWayHome.h"
#include "NWHGameInstance.h"
#include "Engine/DataTable.h"
#include "GameFramework/Pawn.h"
#include "Kismet/GameplayStatics.h"

ANWHMissionManager::ANWHMissionManager()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.TickInterval = 0.25f;
}

void ANWHMissionManager::BeginPlay()
{
	Super::BeginPlay();
}

void ANWHMissionManager::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);

	if (!bHasActiveMission || ActiveMission.CompletionRadiusCm <= 0.0f)
	{
		return;
	}

	if (const APawn* PlayerPawn = UGameplayStatics::GetPlayerPawn(this, 0))
	{
		const float DistSq = FVector::DistSquared(PlayerPawn->GetActorLocation(), ActiveMission.ObjectiveWorldLocationCm);
		const float RadiusSq = FMath::Square(ActiveMission.CompletionRadiusCm);
		if (DistSq <= RadiusSq)
		{
			CompleteCurrentMission();
		}
	}
}

bool ANWHMissionManager::StartMissionById(FName MissionId)
{
	if (MissionId.IsNone())
	{
		return false;
	}

	if (MissionDataTable)
	{
		if (const FNWHMissionRow* FoundRow = MissionDataTable->FindRow<FNWHMissionRow>(MissionId, TEXT("ANWHMissionManager::StartMissionById")))
		{
			ActiveMission = *FoundRow;
			bHasActiveMission = true;

			if (UNWHGameInstance* GI = GetGameInstance<UNWHGameInstance>())
			{
				GI->ActiveMissionId = ActiveMission.MissionId;
				GI->CurrentStoryAct = ActiveMission.ActNumber;
				if (ActiveMission.bTriggersZesaBlackout)
				{
					GI->SetZesaGridState(ENWHZesaGridState::Blackout);
				}
			}

			UE_LOG(LogNoWayHome, Log, TEXT("Mission Started: %s (%s)"), *ActiveMission.MissionId.ToString(), *ActiveMission.Title.ToString());
			OnMissionStarted.Broadcast(ActiveMission);
			return true;
		}
	}

	// Fallback default mission stub when DataTable is not yet populated in editor
	ActiveMission = FNWHMissionRow();
	ActiveMission.MissionId = MissionId;
	ActiveMission.Title = FText::FromString(TEXT("Joina City Signal Trace"));
	ActiveMission.ObjectiveSummary = FText::FromString(TEXT("Meet Aria near Joina City in Harare CBD to inspect the Gold Mafia ledger."));
	ActiveMission.ActNumber = 1;
	ActiveMission.TargetDistrict = ENWHHarareDistrict::LOC_01_HarareCBD;
	ActiveMission.CompletionRadiusCm = 0.0f;
	bHasActiveMission = true;
	OnMissionStarted.Broadcast(ActiveMission);
	return true;
}

void ANWHMissionManager::CompleteCurrentMission()
{
	if (!bHasActiveMission)
	{
		return;
	}

	const FNWHMissionRow CompletedMission = ActiveMission;
	bHasActiveMission = false;

	if (UNWHGameInstance* GI = GetGameInstance<UNWHGameInstance>())
	{
		GI->MarkMissionCompleted(CompletedMission.MissionId);
		if (CompletedMission.RewardUsdCents > 0)
		{
			GI->ModifyWalletUsdCents(CompletedMission.RewardUsdCents);
		}
	}

	UE_LOG(LogNoWayHome, Log, TEXT("Mission Completed: %s"), *CompletedMission.MissionId.ToString());
	OnMissionCompleted.Broadcast(CompletedMission);

	if (!CompletedMission.NextMissionId.IsNone())
	{
		StartMissionById(CompletedMission.NextMissionId);
	}
}
