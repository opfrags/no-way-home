// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "NWHGameTypes.h"
#include "NWHMissionManager.generated.h"

class UDataTable;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnMissionStarted, const FNWHMissionRow&, MissionData);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnMissionCompleted, const FNWHMissionRow&, MissionData);

/**
 * Manages the 56+ hour Harare Gold Mafia storyline & side-quest mission progression.
 */
UCLASS()
class NOWAYHOME_API ANWHMissionManager : public AActor
{
	GENERATED_BODY()

public:
	ANWHMissionManager();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaTime) override;

	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Missions")
	bool StartMissionById(FName MissionId);

	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Missions")
	void CompleteCurrentMission();

	UFUNCTION(BlueprintPure, Category = "NoWayHome|Missions")
	bool HasActiveMission() const { return bHasActiveMission; }

	UFUNCTION(BlueprintPure, Category = "NoWayHome|Missions")
	const FNWHMissionRow& GetActiveMission() const { return ActiveMission; }

public:
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|Missions")
	TObjectPtr<UDataTable> MissionDataTable;

	UPROPERTY(BlueprintAssignable, Category = "NoWayHome|Missions")
	FOnMissionStarted OnMissionStarted;

	UPROPERTY(BlueprintAssignable, Category = "NoWayHome|Missions")
	FOnMissionCompleted OnMissionCompleted;

protected:
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "NoWayHome|Missions")
	FNWHMissionRow ActiveMission;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "NoWayHome|Missions")
	bool bHasActiveMission = false;
};
