// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "NWHGameTypes.h"
#include "NWHHarareNPC.generated.h"

class UMaterialInterface;
class UMaterialInstanceDynamic;

/**
 * Individual unique Harare citizen NPC supporting the 16 V20 parametric body morph targets,
 * 8 2K Zimbabwean skin PBR texture sets, and district street-life mocap playback.
 */
UCLASS()
class NOWAYHOME_API ANWHHarareNPC : public ACharacter
{
	GENERATED_BODY()

public:
	ANWHHarareNPC();

	/** Applies a unique FNWHCharacterRow profile (morphs, height scale, skin PBR set, and district metadata). */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|NPC")
	void InitializeFromCharacterRow(const FNWHCharacterRow& Row, UMaterialInterface* SkinBaseMaterial = nullptr);

	/** Applies primary and optional secondary conflict-free V20 body morph targets on the SkeletalMesh. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|NPC")
	void ApplyBodyMorphTargets(FName PrimaryMorph, float PrimaryWeight, FName SecondaryMorph, float SecondaryWeight);

	UFUNCTION(BlueprintPure, Category = "NoWayHome|NPC")
	FName GetCharacterId() const { return CharacterProfile.CharacterId; }

	UFUNCTION(BlueprintPure, Category = "NoWayHome|NPC")
	const FNWHCharacterRow& GetCharacterProfile() const { return CharacterProfile; }

protected:
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "NoWayHome|NPC")
	FNWHCharacterRow CharacterProfile;

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInstanceDynamic> DynamicSkinMaterial;
};
