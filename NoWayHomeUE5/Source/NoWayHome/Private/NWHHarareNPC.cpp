// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#include "NWHHarareNPC.h"
#include "NoWayHome.h"
#include "Components/CapsuleComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Materials/MaterialInstanceDynamic.h"

ANWHHarareNPC::ANWHHarareNPC()
{
	PrimaryActorTick.bCanEverTick = false;

	GetCapsuleComponent()->InitCapsuleSize(34.0f, 88.0f);

	if (UCharacterMovementComponent* MoveComp = GetCharacterMovement())
	{
		MoveComp->bOrientRotationToMovement = true;
		MoveComp->MaxWalkSpeed = 145.0f;
	}

	AutoPossessAI = EAutoPossessAI::PlacedInWorldOrSpawned;
}

void ANWHHarareNPC::InitializeFromCharacterRow(const FNWHCharacterRow& Row, UMaterialInterface* SkinBaseMaterial)
{
	CharacterProfile = Row;

	if (USkeletalMeshComponent* SkelComp = GetMesh())
	{
		if (Row.SkeletalMeshAsset.IsValid())
		{
			SkelComp->SetSkeletalMesh(Row.SkeletalMeshAsset.Get());
		}

		// Apply proportional height scale relative to 178 cm baseline
		const float HeightScale = FMath::Clamp(Row.TargetHeightCm / 178.0f, 0.86f, 1.14f);
		SkelComp->SetRelativeScale3D(FVector(HeightScale));

		ApplyBodyMorphTargets(
			Row.PrimaryBodyMorphName,
			Row.PrimaryBodyMorphWeight,
			Row.SecondaryBodyMorphName,
			Row.SecondaryBodyMorphWeight);

		if (SkinBaseMaterial)
		{
			DynamicSkinMaterial = UMaterialInstanceDynamic::Create(SkinBaseMaterial, this);
			if (DynamicSkinMaterial)
			{
				SkelComp->SetMaterial(0, DynamicSkinMaterial);
			}
		}
	}

	UE_LOG(LogNoWayHome, Verbose, TEXT("ANWHHarareNPC initialized: %s (%s) | Morph=%s | Skin=%s"),
		*Row.CharacterId.ToString(),
		*Row.DisplayName.ToString(),
		*Row.PrimaryBodyMorphName.ToString(),
		*Row.SkinPBRSetId.ToString());
}

void ANWHHarareNPC::ApplyBodyMorphTargets(FName PrimaryMorph, float PrimaryWeight, FName SecondaryMorph, float SecondaryWeight)
{
	USkeletalMeshComponent* SkelComp = GetMesh();
	if (!SkelComp)
	{
		return;
	}

	SkelComp->ClearMorphTargets();

	if (!PrimaryMorph.IsNone())
	{
		SkelComp->SetMorphTarget(PrimaryMorph, FMath::Clamp(PrimaryWeight, 0.0f, 1.0f));
	}

	if (!SecondaryMorph.IsNone() && SecondaryMorph != PrimaryMorph && SecondaryWeight > 0.01f)
	{
		SkelComp->SetMorphTarget(SecondaryMorph, FMath::Clamp(SecondaryWeight, 0.0f, 0.5f));
	}
}
