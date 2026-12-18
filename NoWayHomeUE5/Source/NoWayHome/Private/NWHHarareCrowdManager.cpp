// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#include "NWHHarareCrowdManager.h"
#include "Engine/World.h"
#include "NoWayHome.h"
#include "NWHHarareNPC.h"
#include "Engine/DataTable.h"
#include "NavigationSystem.h"

namespace NWHCrowdCatalog
{
	static const FName MaleMorphPresets[9] = {
		TEXT("01_Athletic_Male"),
		TEXT("02_Slim_Youth_Male"),
		TEXT("03_Muscular_Heavy_Male"),
		TEXT("04_Mature_Elder_Male"),
		TEXT("07_Tall_Lean_Male"),
		TEXT("08_Short_Compact_Male"),
		TEXT("09_Heavy_Fat_Male"),
		TEXT("10_Tall_Heavy_Male"),
		TEXT("11_Short_Slim_Male")
	};

	static const FName FemaleMorphPresets[7] = {
		TEXT("05_Athletic_Natural_Female"),
		TEXT("06_Curvy_Full_Female"),
		TEXT("12_Tall_Athletic_Female"),
		TEXT("13_Short_Petite_Female"),
		TEXT("14_PlusSize_Heavy_Female"),
		TEXT("15_Mature_Elder_Female"),
		TEXT("16_Broad_Strong_Female")
	};

	static const FName MaleSkinSets[4] = {
		TEXT("skin_male_athletic_warm"),
		TEXT("skin_male_elder_weathered"),
		TEXT("skin_male_heavy_rich"),
		TEXT("skin_male_youth_deep")
	};

	static const FName FemaleSkinSets[4] = {
		TEXT("skin_female_deep_melanin"),
		TEXT("skin_female_elder_warm"),
		TEXT("skin_female_natural_mid"),
		TEXT("skin_female_warm_glow")
	};
}

ANWHHarareCrowdManager::ANWHHarareCrowdManager()
{
	PrimaryActorTick.bCanEverTick = false;
	NPCClass = ANWHHarareNPC::StaticClass();
}

void ANWHHarareCrowdManager::BeginPlay()
{
	Super::BeginPlay();
	BuildCatalogFromDataTableOrDefaults();
}

void ANWHHarareCrowdManager::BuildCatalogFromDataTableOrDefaults()
{
	RegisteredCitizens.Empty();

	if (CharacterRegistryTable)
	{
		TArray<FNWHCharacterRow*> Rows;
		CharacterRegistryTable->GetAllRows<FNWHCharacterRow>(TEXT("ANWHHarareCrowdManager"), Rows);
		TSet<FName> SeenIds;
		for (const FNWHCharacterRow* Row : Rows)
		{
			if (Row && !Row->CharacterId.IsNone() && !SeenIds.Contains(Row->CharacterId))
			{
				SeenIds.Add(Row->CharacterId);
				RegisteredCitizens.Add(*Row);
			}
		}
	}

	if (RegisteredCitizens.Num() > 0)
	{
		UE_LOG(LogNoWayHome, Log, TEXT("ANWHHarareCrowdManager: Loaded %d unique citizens from DataTable."), RegisteredCitizens.Num());
		return;
	}

	// Deterministic 160-character Harare fallback catalog (14 districts x 10 rotating + 20 core/side leads)
	constexpr int32 TotalDistricts = 14;
	constexpr int32 CitizensPerDistrict = 10;
	int32 GlobalIdx = 0;

	for (int32 DistIdx = 0; DistIdx < TotalDistricts; ++DistIdx)
	{
		const ENWHHarareDistrict District = static_cast<ENWHHarareDistrict>(DistIdx);
		for (int32 LocalIdx = 0; LocalIdx < CitizensPerDistrict; ++LocalIdx)
		{
			FNWHCharacterRow Row;
			Row.CharacterId = FName(*FString::Printf(TEXT("HRE_LOC%02d_CIT_%02d"), DistIdx + 1, LocalIdx + 1));
			Row.DisplayName = FText::FromString(FString::Printf(TEXT("Harare Citizen %03d"), GlobalIdx + 1));
			Row.HomeDistrict = District;
			Row.bIsFemale = (LocalIdx % 2) == 1;
			Row.PrimaryBodyMorphName = Row.bIsFemale
				? NWHCrowdCatalog::FemaleMorphPresets[(GlobalIdx / 2) % 7]
				: NWHCrowdCatalog::MaleMorphPresets[(GlobalIdx / 2) % 9];
			Row.PrimaryBodyMorphWeight = 1.0f;
			Row.SkinPBRSetId = Row.bIsFemale
				? NWHCrowdCatalog::FemaleSkinSets[LocalIdx % 4]
				: NWHCrowdCatalog::MaleSkinSets[LocalIdx % 4];
			Row.TargetHeightCm = Row.bIsFemale ? (164.0f + (LocalIdx % 5) * 2.5f) : (174.0f + (LocalIdx % 5) * 3.0f);
			RegisteredCitizens.Add(Row);
			++GlobalIdx;
		}
	}

	for (int32 LeadIdx = 0; LeadIdx < 20; ++LeadIdx)
	{
		FNWHCharacterRow Lead;
		Lead.CharacterId = FName(*FString::Printf(TEXT("HRE_LEAD_%02d"), LeadIdx + 1));
		Lead.DisplayName = FText::FromString(FString::Printf(TEXT("Harare Story Lead %02d"), LeadIdx + 1));
		Lead.bIsCoreStoryline = LeadIdx < 10;
		Lead.bIsFemale = (LeadIdx % 2) == 1;
		Lead.HomeDistrict = static_cast<ENWHHarareDistrict>(LeadIdx % TotalDistricts);
		Lead.PrimaryBodyMorphName = Lead.bIsFemale
			? NWHCrowdCatalog::FemaleMorphPresets[LeadIdx % 7]
			: NWHCrowdCatalog::MaleMorphPresets[LeadIdx % 9];
		Lead.SkinPBRSetId = Lead.bIsFemale
			? NWHCrowdCatalog::FemaleSkinSets[LeadIdx % 4]
			: NWHCrowdCatalog::MaleSkinSets[LeadIdx % 4];
		RegisteredCitizens.Add(Lead);
	}

	UE_LOG(LogNoWayHome, Log, TEXT("ANWHHarareCrowdManager: Built deterministic 160-character Harare catalog (%d unique entries)."), RegisteredCitizens.Num());
}

void ANWHHarareCrowdManager::ClearActiveCrowd()
{
	for (ANWHHarareNPC* NPC : ActiveSpawnedNPCs)
	{
		if (IsValid(NPC))
		{
			NPC->Destroy();
		}
	}
	ActiveSpawnedNPCs.Empty();
}

int32 ANWHHarareCrowdManager::RotateAndPopulateDistrict(ENWHHarareDistrict DistrictId, const FVector& DistrictOriginCm)
{
	if (RegisteredCitizens.Num() == 0)
	{
		BuildCatalogFromDataTableOrDefaults();
	}

	ClearActiveCrowd();

	UWorld* World = GetWorld();
	if (!World || !NPCClass)
	{
		return 0;
	}

	int32& VisitCount = DistrictVisitCounters.FindOrAdd(DistrictId);
	++VisitCount;

	TArray<const FNWHCharacterRow*> DistrictPool;
	for (const FNWHCharacterRow& Row : RegisteredCitizens)
	{
		if (Row.HomeDistrict == DistrictId)
		{
			DistrictPool.Add(&Row);
		}
	}

	const int32 SpawnTarget = FMath::Min(MaxActiveNPCsPerDistrict, DistrictPool.Num());
	TSet<FName> ActiveCharacterIds;
	FActorSpawnParameters SpawnParams;
	SpawnParams.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AdjustIfPossibleButAlwaysSpawn;

	UNavigationSystemV1* NavSys = FNavigationSystem::GetCurrent<UNavigationSystemV1>(World);

	for (int32 i = 0; i < SpawnTarget; ++i)
	{
		const int32 RotatedIdx = (i + VisitCount) % DistrictPool.Num();
		const FNWHCharacterRow* Profile = DistrictPool[RotatedIdx];
		if (!Profile || ActiveCharacterIds.Contains(Profile->CharacterId))
		{
			continue;
		}
		ActiveCharacterIds.Add(Profile->CharacterId);

		const float AngleRad = (2.0f * PI * static_cast<float>(i)) / FMath::Max(1, SpawnTarget);
		FVector SpawnLoc = DistrictOriginCm + FVector(FMath::Cos(AngleRad) * 900.0f, FMath::Sin(AngleRad) * 900.0f, 100.0f);
		if (NavSys)
		{
			FNavLocation NavLoc;
			if (NavSys->GetRandomReachablePointInRadius(DistrictOriginCm, 2200.0f, NavLoc))
			{
				SpawnLoc = NavLoc.Location + FVector(0.0f, 0.0f, 90.0f);
			}
		}

		const FRotator SpawnRot(0.0f, FMath::RadiansToDegrees(AngleRad) + 180.0f, 0.0f);
		if (ANWHHarareNPC* Spawned = World->SpawnActor<ANWHHarareNPC>(NPCClass, SpawnLoc, SpawnRot, SpawnParams))
		{
			UMaterialInterface* SkinMat = nullptr;
			if (const TObjectPtr<UMaterialInterface>* FoundMat = ZimbabweanSkinPBRMaterials.Find(Profile->SkinPBRSetId))
			{
				SkinMat = FoundMat->Get();
			}
			Spawned->InitializeFromCharacterRow(*Profile, SkinMat);
			ActiveSpawnedNPCs.Add(Spawned);
		}
	}

	OnDistrictCrowdRotated.Broadcast(DistrictId, VisitCount, ActiveSpawnedNPCs.Num());
	return ActiveSpawnedNPCs.Num();
}

bool ANWHHarareCrowdManager::AreMorphPresetsCompatible(FName PrimaryMorph, FName SecondaryMorph)
{
	if (PrimaryMorph.IsNone() || SecondaryMorph.IsNone() || PrimaryMorph == SecondaryMorph)
	{
		return false;
	}

	const FString A = PrimaryMorph.ToString().ToLower();
	const FString B = SecondaryMorph.ToString().ToLower();

	auto Conflicts = [&A, &B](const TCHAR* T1, const TCHAR* T2) -> bool
	{
		return (A.Contains(T1) && B.Contains(T2)) || (A.Contains(T2) && B.Contains(T1));
	};

	if (Conflicts(TEXT("tall"), TEXT("short")) || Conflicts(TEXT("tall"), TEXT("petite")) || Conflicts(TEXT("tall"), TEXT("compact")))
	{
		return false;
	}
	if (Conflicts(TEXT("slim"), TEXT("heavy")) || Conflicts(TEXT("slim"), TEXT("fat")) || Conflicts(TEXT("slim"), TEXT("plussize")))
	{
		return false;
	}
	if (Conflicts(TEXT("lean"), TEXT("heavy")) || Conflicts(TEXT("lean"), TEXT("fat")) || Conflicts(TEXT("youth"), TEXT("elder")))
	{
		return false;
	}

	return true;
}
