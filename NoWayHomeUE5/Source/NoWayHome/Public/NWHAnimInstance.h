// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#pragma once

#include "CoreMinimal.h"
#include "Animation/AnimInstance.h"
#include "NWHAnimInstance.generated.h"

class ACharacter;

/**
 * Stride-locked real mocap Animation Instance for Harare protagonists and NPCs.
 * Replaces the legacy animation driver with UE5 NativeUpdateAnimation stride-rate locking
 * so foot plants never slide on Harare tarmac or granite terrain.
 */
UCLASS()
class NOWAYHOME_API UNWHAnimInstance : public UAnimInstance
{
	GENERATED_BODY()

public:
	UNWHAnimInstance();

	virtual void NativeInitializeAnimation() override;
	virtual void NativeUpdateAnimation(float DeltaSeconds) override;

	/** Computes stride-locked play rate from actual ground speed vs authored mocap stride speed. */
	UFUNCTION(BlueprintPure, Category = "NoWayHome|Animation")
	float ComputeStrideLockedPlayRate(float ActualSpeedCmPerSec, float AuthoredStrideCmPerSec) const;

public:
	UPROPERTY(BlueprintReadOnly, Category = "Locomotion")
	float GroundSpeedCmPerSec = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Locomotion")
	float MovementDirectionDeg = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Locomotion")
	float StridePlayRate = 1.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Locomotion")
	bool bIsMoving = false;

	UPROPERTY(BlueprintReadOnly, Category = "Locomotion")
	bool bIsFalling = false;

	UPROPERTY(BlueprintReadOnly, Category = "Locomotion")
	bool bIsCrouching = false;

	UPROPERTY(BlueprintReadOnly, Category = "Locomotion")
	bool bIsSprinting = false;

	UPROPERTY(BlueprintReadOnly, Category = "Locomotion")
	bool bIsInSmartphoneMode = false;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Locomotion|StrideLock")
	float AuthoredWalkSpeedCmPerSec = 145.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Locomotion|StrideLock")
	float AuthoredJogSpeedCmPerSec = 350.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Locomotion|StrideLock")
	float AuthoredSprintSpeedCmPerSec = 560.0f;

protected:
	UPROPERTY(Transient)
	TObjectPtr<ACharacter> OwningCharacter;
};
