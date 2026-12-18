// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "NWHGameTypes.h"
#include "NWHGameMode.generated.h"

class ANWHHarareCrowdManager;
class ANWHDistrictStreamer;
class ANWHMissionManager;

/**
 * Primary UE5 GameMode for "No Way Home" (Harare, Zimbabwe).
 * Spawns and coordinates the Player Character, 160-character Harare Crowd Manager,
 * 14-district World Partition Streamer, and Gold Mafia Mission Manager.
 */
UCLASS()
class NOWAYHOME_API ANWHGameMode : public AGameModeBase
{
	GENERATED_BODY()

public:
	ANWHGameMode();

	virtual void StartPlay() override;

	UFUNCTION(BlueprintPure, Category = "NoWayHome|Systems")
	ANWHHarareCrowdManager* GetCrowdManager() const { return CrowdManager; }

	UFUNCTION(BlueprintPure, Category = "NoWayHome|Systems")
	ANWHDistrictStreamer* GetDistrictStreamer() const { return DistrictStreamer; }

	UFUNCTION(BlueprintPure, Category = "NoWayHome|Systems")
	ANWHMissionManager* GetMissionManager() const { return MissionManager; }

protected:
	void SpawnCoreHarareSystems();

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "NoWayHome|Classes")
	TSubclassOf<ANWHHarareCrowdManager> CrowdManagerClass;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "NoWayHome|Classes")
	TSubclassOf<ANWHDistrictStreamer> DistrictStreamerClass;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "NoWayHome|Classes")
	TSubclassOf<ANWHMissionManager> MissionManagerClass;

	UPROPERTY(BlueprintReadOnly, Category = "NoWayHome|Systems")
	TObjectPtr<ANWHHarareCrowdManager> CrowdManager;

	UPROPERTY(BlueprintReadOnly, Category = "NoWayHome|Systems")
	TObjectPtr<ANWHDistrictStreamer> DistrictStreamer;

	UPROPERTY(BlueprintReadOnly, Category = "NoWayHome|Systems")
	TObjectPtr<ANWHMissionManager> MissionManager;
};
