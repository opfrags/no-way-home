// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "NWHGameTypes.h"
#include "NWHHarareCrowdManager.generated.h"

class UDataTable;
class ANWHHarareNPC;
class UMaterialInterface;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_ThreeParams(FOnDistrictCrowdRotated, ENWHHarareDistrict, DistrictId, int32, VisitIndex, int32, ActiveCount);

/**
 * Spawns and manages up to 160 unique, non-clone Harare citizens across LOC-01 through LOC-14
 * with deterministic 16-body-type morph blends and 8 2K Zimbabwean skin PBR sets.
 */
UCLASS()
class NOWAYHOME_API ANWHHarareCrowdManager : public AActor
{
	GENERATED_BODY()

public:
	ANWHHarareCrowdManager();

	virtual void BeginPlay() override;

	/** Rotates and populates unique non-clone citizens for the specified Harare district. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Crowd")
	int32 RotateAndPopulateDistrict(ENWHHarareDistrict DistrictId, const FVector& DistrictOriginCm = FVector::ZeroVector);

	/** Despawns all active crowd NPCs cleanly before streaming another district. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Crowd")
	void ClearActiveCrowd();

	/** Returns total indexed unique Harare citizens (target 160 across 14 districts + core/side casts). */
	UFUNCTION(BlueprintPure, Category = "NoWayHome|Crowd")
	int32 GetTotalRegisteredCitizenCount() const { return RegisteredCitizens.Num(); }

	/** Verifies that two V20 body morph presets do not violate anatomical trait conflict rules. */
	UFUNCTION(BlueprintPure, Category = "NoWayHome|Crowd")
	static bool AreMorphPresetsCompatible(FName PrimaryMorph, FName SecondaryMorph);

public:
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|Crowd")
	TObjectPtr<UDataTable> CharacterRegistryTable;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "NoWayHome|Crowd")
	TSubclassOf<ANWHHarareNPC> NPCClass;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|Crowd")
	TMap<FName, TObjectPtr<UMaterialInterface>> ZimbabweanSkinPBRMaterials;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|Crowd")
	int32 MaxActiveNPCsPerDistrict = 10;

	UPROPERTY(BlueprintAssignable, Category = "NoWayHome|Crowd")
	FOnDistrictCrowdRotated OnDistrictCrowdRotated;

protected:
	void BuildCatalogFromDataTableOrDefaults();

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "NoWayHome|Crowd")
	TArray<FNWHCharacterRow> RegisteredCitizens;

	UPROPERTY(Transient)
	TArray<TObjectPtr<ANWHHarareNPC>> ActiveSpawnedNPCs;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "NoWayHome|Crowd")
	TMap<ENWHHarareDistrict, int32> DistrictVisitCounters;
};
