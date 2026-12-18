// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#include "NWHAnimInstance.h"
#include "NWHPlayerCharacter.h"
#include "GameFramework/Character.h"
#include "GameFramework/CharacterMovementComponent.h"

UNWHAnimInstance::UNWHAnimInstance()
{
}

void UNWHAnimInstance::NativeInitializeAnimation()
{
	Super::NativeInitializeAnimation();
	OwningCharacter = Cast<ACharacter>(TryGetPawnOwner());
}

void UNWHAnimInstance::NativeUpdateAnimation(float DeltaSeconds)
{
	Super::NativeUpdateAnimation(DeltaSeconds);

	if (!OwningCharacter)
	{
		OwningCharacter = Cast<ACharacter>(TryGetPawnOwner());
	}
	if (!OwningCharacter)
	{
		return;
	}

	const FVector Velocity = OwningCharacter->GetVelocity();
	const FVector HorizontalVel(Velocity.X, Velocity.Y, 0.0f);
	GroundSpeedCmPerSec = HorizontalVel.Size();
	bIsMoving = GroundSpeedCmPerSec > 8.0f;

	if (const UCharacterMovementComponent* MoveComp = OwningCharacter->GetCharacterMovement())
	{
		bIsFalling = MoveComp->IsFalling();
		bIsCrouching = MoveComp->IsCrouching();
	}

	if (const ANWHPlayerCharacter* PlayerChar = Cast<ANWHPlayerCharacter>(OwningCharacter))
	{
		bIsSprinting = PlayerChar->IsSprinting();
		bIsInSmartphoneMode = PlayerChar->IsInSmartphoneMode();
	}

	if (bIsMoving)
	{
		const FRotator ActorRot = OwningCharacter->GetActorRotation();
		const FVector LocalDir = ActorRot.UnrotateVector(HorizontalVel.GetSafeNormal());
		MovementDirectionDeg = FMath::RadiansToDegrees(FMath::Atan2(LocalDir.Y, LocalDir.X));
	}
	else
	{
		MovementDirectionDeg = 0.0f;
	}

	float ReferenceStride = AuthoredWalkSpeedCmPerSec;
	if (GroundSpeedCmPerSec > 440.0f)
	{
		ReferenceStride = AuthoredSprintSpeedCmPerSec;
	}
	else if (GroundSpeedCmPerSec > 230.0f)
	{
		ReferenceStride = AuthoredJogSpeedCmPerSec;
	}

	StridePlayRate = ComputeStrideLockedPlayRate(GroundSpeedCmPerSec, ReferenceStride);
}

float UNWHAnimInstance::ComputeStrideLockedPlayRate(float ActualSpeedCmPerSec, float AuthoredStrideCmPerSec) const
{
	if (ActualSpeedCmPerSec <= 8.0f || AuthoredStrideCmPerSec <= 1.0f)
	{
		return 1.0f;
	}
	return FMath::Clamp(ActualSpeedCmPerSec / AuthoredStrideCmPerSec, 0.65f, 1.45f);
}
