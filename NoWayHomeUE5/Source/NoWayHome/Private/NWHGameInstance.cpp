// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#include "NWHGameInstance.h"
#include "NoWayHome.h"

UNWHGameInstance::UNWHGameInstance()
{
}

void UNWHGameInstance::Init()
{
	Super::Init();
	UE_LOG(LogNoWayHome, Log, TEXT("UNWHGameInstance initialized — Harare, Zimbabwe | Act %d | Time %.2fh | ZESA State %d"),
		CurrentStoryAct, HarareTimeOfDayHours, static_cast<int32>(ZesaGridState));
}

void UNWHGameInstance::AdjustTrustPillar(FName PillarName, float Delta)
{
	auto ApplyClamp = [Delta](float& Value)
	{
		Value = FMath::Clamp(Value + Delta, 0.0f, 100.0f);
	};

	if (PillarName == TEXT("FamilyTrust"))
	{
		ApplyClamp(TrustMatrix.FamilyTrust);
	}
	else if (PillarName == TEXT("AriaBond"))
	{
		ApplyClamp(TrustMatrix.AriaBond);
	}
	else if (PillarName == TEXT("MbareStreetRep"))
	{
		ApplyClamp(TrustMatrix.MbareStreetRep);
	}
	else if (PillarName == TEXT("GoldSyndicateStanding"))
	{
		ApplyClamp(TrustMatrix.GoldSyndicateStanding);
	}
	else if (PillarName == TEXT("CivicPressCredibility"))
	{
		ApplyClamp(TrustMatrix.CivicPressCredibility);
	}
	else if (PillarName == TEXT("PoliceHeat"))
	{
		ApplyClamp(TrustMatrix.PoliceHeat);
	}
	else if (PillarName == TEXT("HarareCommunityTrust"))
	{
		ApplyClamp(TrustMatrix.HarareCommunityTrust);
	}
	else
	{
		UE_LOG(LogNoWayHome, Warning, TEXT("AdjustTrustPillar: Unknown pillar '%s'"), *PillarName.ToString());
		return;
	}

	const ENWHEndingBranch Projected = TrustMatrix.EvaluateEndingBranch();
	OnTrustMatrixUpdated.Broadcast(TrustMatrix, Projected);
}

ENWHEndingBranch UNWHGameInstance::GetProjectedEndingBranch() const
{
	return TrustMatrix.EvaluateEndingBranch();
}

void UNWHGameInstance::SetZesaGridState(ENWHZesaGridState NewState)
{
	if (ZesaGridState != NewState)
	{
		ZesaGridState = NewState;
		UE_LOG(LogNoWayHome, Log, TEXT("ZESA Grid State changed to %d"), static_cast<int32>(ZesaGridState));
		OnZesaGridStateChanged.Broadcast(ZesaGridState);
	}
}

bool UNWHGameInstance::IsDistrictPoweredByZesa(ENWHHarareDistrict District) const
{
	if (ZesaGridState == ENWHZesaGridState::GridOnline)
	{
		return true;
	}
	if (ZesaGridState == ENWHZesaGridState::Blackout)
	{
		return false;
	}

	const int32 DistrictIndex = static_cast<int32>(District);
	if (ZesaGridState == ENWHZesaGridState::Stage1Shedding)
	{
		// Stage 1: rolling odd/even high-density & industrial suburbs shed based on day parity
		const bool bEvenDay = (HarareDayNumber % 2) == 0;
		return bEvenDay ? ((DistrictIndex % 2) == 0) : ((DistrictIndex % 2) == 1);
	}

	// Stage 2: only CBD critical corridors and RGM International Airport maintain feeder lines
	return District == ENWHHarareDistrict::LOC_01_HarareCBD ||
		District == ENWHHarareDistrict::LOC_12_AirportRdRGMIntl;
}

void UNWHGameInstance::AdvanceHarareTime(float DeltaHours)
{
	if (DeltaHours <= 0.0f)
	{
		return;
	}

	HarareTimeOfDayHours += DeltaHours;
	while (HarareTimeOfDayHours >= 24.0f)
	{
		HarareTimeOfDayHours -= 24.0f;
		++HarareDayNumber;
	}

	// Evening peak load-shedding window in Harare (18:30 - 21:30)
	if (HarareTimeOfDayHours >= 18.5f && HarareTimeOfDayHours <= 21.5f && ZesaGridState == ENWHZesaGridState::GridOnline)
	{
		SetZesaGridState(ENWHZesaGridState::Stage1Shedding);
	}
	else if (HarareTimeOfDayHours >= 6.0f && HarareTimeOfDayHours < 18.5f && ZesaGridState == ENWHZesaGridState::Stage1Shedding)
	{
		SetZesaGridState(ENWHZesaGridState::GridOnline);
	}
}

void UNWHGameInstance::SetHarareWeather(ENWHHarareWeather NewWeather)
{
	if (CurrentWeather != NewWeather)
	{
		CurrentWeather = NewWeather;
		OnHarareWeatherChanged.Broadcast(CurrentWeather);
	}
}

void UNWHGameInstance::SetCurrentDistrict(ENWHHarareDistrict NewDistrict)
{
	if (CurrentDistrict != NewDistrict)
	{
		CurrentDistrict = NewDistrict;
		UE_LOG(LogNoWayHome, Log, TEXT("Entered Harare District index %d"), static_cast<int32>(CurrentDistrict));
		OnActiveDistrictChanged.Broadcast(CurrentDistrict);
	}
}

bool UNWHGameInstance::ModifyWalletUsdCents(int32 DeltaCents)
{
	if (WalletUsdCents + DeltaCents < 0)
	{
		return false;
	}
	WalletUsdCents += DeltaCents;
	return true;
}

void UNWHGameInstance::MarkMissionCompleted(FName MissionId)
{
	if (!MissionId.IsNone())
	{
		CompletedMissionIds.Add(MissionId);
	}
}

bool UNWHGameInstance::IsMissionCompleted(FName MissionId) const
{
	return CompletedMissionIds.Contains(MissionId);
}
