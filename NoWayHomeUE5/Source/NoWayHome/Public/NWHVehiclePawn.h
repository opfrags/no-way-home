// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#pragma once

#include "CoreMinimal.h"
#include "WheeledVehiclePawn.h"
#include "InputActionValue.h"
#include "NWHGameTypes.h"
#include "NWHVehiclePawn.generated.h"

class USpringArmComponent;
class UCameraComponent;
class UInputMappingContext;
class UInputAction;
class ANWHPlayerCharacter;
class APlayerController;

/**
 * Right-Hand-Drive Chaos Vehicle Pawn for Harare traffic & player driving:
 * Honda Fit GE6 (Mushikashika), Toyota HiAce Kombi, BMW E30 325is Gusheshe,
 * Toyota Mark X, and Toyota Altezza.
 */
UCLASS()
class NOWAYHOME_API ANWHVehiclePawn : public AWheeledVehiclePawn
{
	GENERATED_BODY()

public:
	ANWHVehiclePawn();

	virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

	/** Returns the world-space right-hand-side driver door entry point (Zimbabwe RHD standard). */
	UFUNCTION(BlueprintPure, Category = "NoWayHome|Vehicle")
	FVector GetDriverDoorWorldLocation() const;

	/** Transfers control from PlayerCharacter into this Harare RHD vehicle. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Vehicle")
	bool EnterVehicleAsDriver(ANWHPlayerCharacter* DriverCharacter, APlayerController* PC);

	/** Exits the vehicle onto the right-hand side curb and returns possession to the protagonist. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Vehicle")
	bool ExitVehicleAsDriver();

	/** Configures Chaos vehicle parameters from an FNWHVehicleRow spec. */
	UFUNCTION(BlueprintCallable, Category = "NoWayHome|Vehicle")
	void ApplyVehicleSpec(const FNWHVehicleRow& Spec);

	UFUNCTION(BlueprintPure, Category = "NoWayHome|Vehicle")
	float GetCurrentSpeedKmh() const;

protected:
	void HandleThrottleInput(const FInputActionValue& Value);
	void HandleBrakeReverseInput(const FInputActionValue& Value);
	void HandleSteeringInput(const FInputActionValue& Value);
	void HandleHandbrakeStart();
	void HandleHandbrakeStop();
	void HandleExitVehicleInput();

protected:
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Camera")
	TObjectPtr<USpringArmComponent> VehicleSpringArm;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Camera")
	TObjectPtr<UCameraComponent> VehicleCamera;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputMappingContext> VehicleMappingContext;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> ThrottleAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> BrakeAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> SteerAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> HandbrakeAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Input")
	TObjectPtr<UInputAction> ExitVehicleAction;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "NoWayHome|Vehicle")
	FNWHVehicleRow VehicleSpec;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "NoWayHome|Vehicle")
	TObjectPtr<ANWHPlayerCharacter> CurrentDriver;
};
