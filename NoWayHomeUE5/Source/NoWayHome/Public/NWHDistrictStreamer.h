// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "NWHGameTypes.h"
#include "NWHDistrictStreamer.generated.h"

class UDataTable;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FOnDistrictStreamed, ENWHHarareDistrict, DistrictId, bool, bLoaded);

/**
 * Coordinates UE5 World Partition Data Layers and spatial district transitions
 * across Harare's 14 canonical zones (LOC-01 Harare CBD through LOC-14 Lake Chivero).
 */
UCLASS()
class NOWAYHOME_API ANWHDistrictStreamer : public AActor
{
	GENERATED_BODY()

public:
	ANWHDistrictStreamer();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaTime) override;

	/** Activates a Harare district's World Partition Data Layer and updates GameInstance state. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|WorldPartition")
	void ActivateDistrict(ENWHHarareDistrict DistrictId);

	/** Evaluates which of the 14 Harare districts is nearest to WorldLocationCm. */
	UFUNCTION(BlueprintPure, Category = "NoWayHome|WorldPartition")
	ENWHHarareDistrict ResolveDistrictAtLocation(const FVector& WorldLocationCm) const;

	UFUNCTION(BlueprintPure, Category = "NoWayHome|WorldPartition")
	ENWHHarareDistrict GetActiveDistrict() const { return ActiveDistrict; }

public:
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|WorldPartition")
	TObjectPtr<UDataTable> DistrictDataTable;

	UPROPERTY(BlueprintAssignable, Category = "NoWayHome|WorldPartition")
	FOnDistrictStreamed OnDistrictStreamed;

protected:
	void BuildDefaultHarareDistrictRegistry();

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "NoWayHome|WorldPartition")
	ENWHHarareDistrict ActiveDistrict = ENWHHarareDistrict::LOC_01_HarareCBD;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "NoWayHome|WorldPartition")
	TMap<ENWHHarareDistrict, FNWHDistrictRow> DistrictRegistry;
};
