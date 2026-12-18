// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "InputActionValue.h"
#include "NWHGameTypes.h"
#include "NWHPlayerCharacter.generated.h"

class USpringArmComponent;
class UCameraComponent;
class USpotLightComponent;
class UMotionWarpingComponent;
class UInputMappingContext;
class UInputAction;
class ANWHVehiclePawn;

/**
 * Playable Harare protagonist (Tendai Moyo / Aria Ndlovu) with UE5 Enhanced Input,
 * Sprint/Fatigue, Crouch/Stealth, Durawall Vaulting, CQC Combat, Smartphone/ZimTok Mode,
 * ZESA Blackout Torch, and Right-Hand-Drive Chaos Vehicle Enter/Exit.
 */
UCLASS()
class NOWAYHOME_API ANWHPlayerCharacter : public ACharacter
{
	GENERATED_BODY()

public:
	ANWHPlayerCharacter();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaTime) override;
	virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Movement")
	void StartSprint();

	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Movement")
	void StopSprint();

	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Movement")
	void ToggleCrouchStealth();

	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Movement")
	bool TryDurawallVault();

	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Combat")
	void PerformCQCStrike();

	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Gadgets")
	void ToggleZimTokSmartphone();

	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Gadgets")
	void ToggleZesaTorch();

	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Vehicle")
	bool TryEnterOrExitNearbyVehicle();

	UFUNCTION(BlueprintPure, Category = "NoWayHome|State")
	float GetStaminaNormalized() const { return MaxStamina > 0.0f ? (CurrentStamina / MaxStamina) : 0.0f; }

	UFUNCTION(BlueprintPure, Category = "NoWayHome|State")
	bool IsSprinting() const { return bIsSprinting; }

	UFUNCTION(BlueprintPure, Category = "NoWayHome|State")
	bool IsVaulting() const { return bIsVaulting; }

	UFUNCTION(BlueprintPure, Category = "NoWayHome|State")
	bool IsInSmartphoneMode() const { return bSmartphoneActive; }

	UFUNCTION(BlueprintPure, Category = "NoWayHome|State")
	bool IsTorchOn() const { return bZesaTorchOn; }

protected:
	void HandleMoveInput(const FInputActionValue& Value);
	void HandleLookInput(const FInputActionValue& Value);
	void UpdateStaminaAndSpeed(float DeltaTime);

protected:
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Camera")
	TObjectPtr<USpringArmComponent> CameraBoom;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Camera")
	TObjectPtr<UCameraComponent> FollowCamera;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Gadgets")
	TObjectPtr<USpotLightComponent> ZesaTorchLight;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Movement")
	TObjectPtr<UMotionWarpingComponent> MotionWarpingComp;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputMappingContext> HarareDefaultMappingContext;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> MoveAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> LookAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> SprintAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> CrouchAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> VaultJumpAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> CQCStrikeAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> SmartphoneAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> ZesaTorchAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> VehicleInteractAction;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Movement")
	float WalkSpeedCmPerSec = 175.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Movement")
	float JogSpeedCmPerSec = 360.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Movement")
	float SprintSpeedCmPerSec = 580.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Movement")
	float CrouchSpeedCmPerSec = 160.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Movement")
	float MaxStamina = 100.0f;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Movement")
	float CurrentStamina = 100.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Movement")
	float DurawallVaultReachCm = 135.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Movement")
	float DurawallMaxHeightCm = 190.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Combat")
	float CQCStrikeCooldownSec = 0.55f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Combat")
	float CQCStrikeRangeCm = 140.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Vehicle")
	float VehicleEnterRadiusCm = 320.0f;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "State")
	bool bIsSprinting = false;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "State")
	bool bIsVaulting = false;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "State")
	bool bSmartphoneActive = false;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "State")
	bool bZesaTorchOn = false;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Vehicle")
	TObjectPtr<ANWHVehiclePawn> ActiveVehicle;

	float LastCQCStrikeTimeSec = -10.0f;
	int32 CQCComboStep = 0;
};
