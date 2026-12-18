// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#pragma once

#include "CoreMinimal.h"
#include "Engine/GameInstance.h"
#include "NWHGameTypes.h"
#include "NWHGameInstance.generated.h"

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnZesaGridStateChanged, ENWHZesaGridState, NewGridState);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnHarareWeatherChanged, ENWHHarareWeather, NewWeather);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FOnTrustMatrixUpdated, const FNWHSevenPillarTrust&, UpdatedTrust, ENWHEndingBranch, ProjectedEnding);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnActiveDistrictChanged, ENWHHarareDistrict, NewDistrict);

/**
 * Persistent UE5 GameInstance for "No Way Home" (Harare, Zimbabwe).
 * Tracks the 56+ hour Gold Mafia storyline state, 7-Pillar Trust / 5-Ending matrix,
 * ZESA load-shedding power grid, and Harare Highveld time-of-day & weather.
 */
UCLASS()
class NOWAYHOME_API UNWHGameInstance : public UGameInstance
{
	GENERATED_BODY()

public:
	UNWHGameInstance();

	virtual void Init() override;

	/** Adjusts one of the 7 trust pillars by Delta (clamped 0..100) and broadcasts ending projection. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Narrative")
	void AdjustTrustPillar(FName PillarName, float Delta);

	/** Evaluates the current ending branch from the 7-Pillar Trust matrix. */
	UFUNCTION(BlueprintPure, Category = "NoWayHome|Narrative")
	ENWHEndingBranch GetProjectedEndingBranch() const;

	/** Updates the global ZESA power grid state across Harare. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|ZESA")
	void SetZesaGridState(ENWHZesaGridState NewState);

	/** Returns true if the given Harare district currently has active ZESA grid power. */
	UFUNCTION(BlueprintPure, Category = "NoWayHome|ZESA")
	bool IsDistrictPoweredByZesa(ENWHHarareDistrict District) const;

	/** Advances Harare Highveld time of day (hours in 0..24) and triggers scheduled ZESA transitions. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|World")
	void AdvanceHarareTime(float DeltaHours);

	/** Updates Harare Highveld weather state. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|World")
	void SetHarareWeather(ENWHHarareWeather NewWeather);

	/** Updates the player's current Harare district and broadcasts district change events. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|World")
	void SetCurrentDistrict(ENWHHarareDistrict NewDistrict);

	/** Adds or spends USD cents in the player's Harare wallet / EcoCash balance. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Economy")
	bool ModifyWalletUsdCents(int32 DeltaCents);

	/** Marks a storyline mission ID as completed. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Narrative")
	void MarkMissionCompleted(FName MissionId);

	UFUNCTION(BlueprintPure, Category = "NoWayHome|Narrative")
	bool IsMissionCompleted(FName MissionId) const;

public:
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|Narrative")
	int32 CurrentStoryAct = 1;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|Narrative")
	FName ActiveMissionId = TEXT("M01_JOINA_STATIC");

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|Narrative")
	TSet<FName> CompletedMissionIds;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|Narrative")
	FNWHSevenPillarTrust TrustMatrix;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|Narrative")
	ENWHPlayableCharacter ActiveProtagonist = ENWHPlayableCharacter::TendaiMoyo;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|ZESA")
	ENWHZesaGridState ZesaGridState = ENWHZesaGridState::GridOnline;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|World", meta = (ClampMin = "0.0", ClampMax = "24.0"))
	float HarareTimeOfDayHours = 9.5f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|World")
	int32 HarareDayNumber = 1;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|World")
	ENWHHarareWeather CurrentWeather = ENWHHarareWeather::ClearHighveldSun;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|World")
	ENWHHarareDistrict CurrentDistrict = ENWHHarareDistrict::LOC_01_HarareCBD;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|Economy")
	int32 WalletUsdCents = 4500;

	UPROPERTY(BlueprintAssignable, Category = "NoWayHome|Events")
	FOnZesaGridStateChanged OnZesaGridStateChanged;

	UPROPERTY(BlueprintAssignable, Category = "NoWayHome|Events")
	FOnHarareWeatherChanged OnHarareWeatherChanged;

	UPROPERTY(BlueprintAssignable, Category = "NoWayHome|Events")
	FOnTrustMatrixUpdated OnTrustMatrixUpdated;

	UPROPERTY(BlueprintAssignable, Category = "NoWayHome|Events")
	FOnActiveDistrictChanged OnActiveDistrictChanged;
};
