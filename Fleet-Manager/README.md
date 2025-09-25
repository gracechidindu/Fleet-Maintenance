# Fleet Maintenance Scheduling Smart Contract

## Overview

This smart contract provides an automated fleet maintenance scheduling system built on the Stacks blockchain using Clarity. It enables fleet owners to register vehicles, track usage data, schedule maintenance based on configurable thresholds, and maintain comprehensive maintenance records.

## Features

- Vehicle registration and management
- Automated maintenance scheduling based on mileage and time intervals
- Maintenance record tracking and completion
- Configurable maintenance thresholds
- Cost estimation for different maintenance types
- Multi-user support with proper authorization controls

## Contract Structure

### Data Maps

- **vehicles**: Stores vehicle information including owner, make, model, mileage, and maintenance intervals
- **maintenance-records**: Tracks all maintenance activities with scheduling and completion details
- **maintenance-thresholds**: Defines default maintenance intervals for different service types

### Error Constants

- `ERR-NOT-AUTHORIZED` (u100): Unauthorized access attempt
- `ERR-VEHICLE-NOT-FOUND` (u101): Vehicle ID does not exist
- `ERR-INVALID-VEHICLE-DATA` (u102): Invalid vehicle registration data
- `ERR-MAINTENANCE-NOT-FOUND` (u103): Maintenance record not found
- `ERR-INVALID-MAINTENANCE-DATA` (u104): Invalid maintenance scheduling data
- `ERR-ALREADY-EXISTS` (u105): Record already exists
- `ERR-INVALID-THRESHOLD` (u106): Invalid maintenance threshold values
- `ERR-MAINTENANCE-ALREADY-COMPLETED` (u107): Maintenance already completed
- `ERR-INVALID-DATE` (u108): Invalid date provided
- `ERR-VEHICLE-IN-MAINTENANCE` (u109): Vehicle currently in maintenance
- `ERR-INVALID-STATUS` (u110): Invalid status value

## Public Functions

### Vehicle Management

#### register-vehicle
```clarity
(register-vehicle (make string-ascii) (model string-ascii) (year uint) 
                 (current-mileage uint) (maintenance-interval-miles uint) 
                 (maintenance-interval-days uint))
```
Registers a new vehicle in the fleet system.

**Parameters:**
- `make`: Vehicle manufacturer (max 50 characters)
- `model`: Vehicle model (max 50 characters) 
- `year`: Manufacturing year (must be > 1900)
- `current-mileage`: Current odometer reading
- `maintenance-interval-miles`: Miles between maintenance services
- `maintenance-interval-days`: Days between maintenance services

**Returns:** Vehicle ID on success

#### update-vehicle-mileage
```clarity
(update-vehicle-mileage (vehicle-id uint) (new-mileage uint))
```
Updates a vehicle's current mileage and automatically checks for maintenance scheduling.

**Authorization:** Vehicle owner only

#### update-vehicle-status
```clarity
(update-vehicle-status (vehicle-id uint) (new-status string-ascii))
```
Updates vehicle status (active, maintenance, inactive).

**Authorization:** Vehicle owner or contract owner

### Maintenance Management

#### schedule-maintenance
```clarity
(schedule-maintenance (vehicle-id uint) (maintenance-type string-ascii) 
                     (scheduled-date uint))
```
Schedules maintenance for a specific vehicle.

**Parameters:**
- `vehicle-id`: Target vehicle identifier
- `maintenance-type`: Type of maintenance service
- `scheduled-date`: Block height when maintenance is scheduled

**Authorization:** Vehicle owner or contract owner

#### complete-maintenance
```clarity
(complete-maintenance (maintenance-id uint) (cost uint) (notes string-ascii))
```
Marks maintenance as completed and updates vehicle records.

**Parameters:**
- `maintenance-id`: Maintenance record identifier
- `cost`: Total cost of maintenance
- `notes`: Additional notes (max 500 characters)

#### cancel-maintenance
```clarity
(cancel-maintenance (maintenance-id uint))
```
Cancels a scheduled maintenance appointment.

### Administrative Functions

#### set-maintenance-threshold
```clarity
(set-maintenance-threshold (maintenance-type string-ascii) (interval-miles uint) 
                          (interval-days uint) (priority-level uint))
```
Sets default maintenance intervals for specific service types.

**Authorization:** Contract owner only

## Read-Only Functions

### Information Retrieval

- `get-vehicle-info(vehicle-id)`: Returns complete vehicle information
- `get-maintenance-record(maintenance-id)`: Returns maintenance record details
- `get-maintenance-threshold(maintenance-type)`: Returns threshold configuration
- `is-maintenance-due(vehicle-id)`: Checks if vehicle needs maintenance
- `calculate-maintenance-cost-estimate(vehicle-id, maintenance-type)`: Estimates maintenance costs

### Data Querying

- `get-vehicles-needing-maintenance()`: Placeholder for off-chain indexing
- `get-vehicle-maintenance-history(vehicle-id)`: Placeholder for off-chain indexing

## Default Maintenance Types

The contract initializes with the following maintenance thresholds:

| Service Type | Miles | Days | Priority |
|--------------|-------|------|----------|
| oil-change | 5,000 | 90 | 1 |
| tire-rotation | 7,500 | 180 | 2 |
| brake-inspection | 12,000 | 365 | 1 |
| transmission-service | 30,000 | 730 | 2 |

## Usage Examples

### Registering a Vehicle
```clarity
(contract-call? .fleet-maintenance register-vehicle 
  "Toyota" "Camry" u2020 u15000 u5000 u90)
```

### Updating Mileage
```clarity
(contract-call? .fleet-maintenance update-vehicle-mileage u1 u18000)
```

### Scheduling Maintenance
```clarity
(contract-call? .fleet-maintenance schedule-maintenance 
  u1 "oil-change" u1000)
```

### Completing Maintenance
```clarity
(contract-call? .fleet-maintenance complete-maintenance 
  u1 u75 "Replaced oil filter and synthetic oil")
```

## Authorization Model

- **Vehicle Owners**: Can manage their own vehicles and schedule/complete maintenance
- **Contract Owner**: Has administrative privileges including threshold management and can perform actions on any vehicle
- **Block Height**: Used as timestamp for scheduling and record keeping

## Integration Notes

- The contract uses block height for time-based calculations
- Off-chain indexing is recommended for complex queries involving multiple records
- Cost estimation provides basic estimates that can be extended with more sophisticated pricing models
- The system automatically checks for due maintenance when mileage is updated

## Deployment

Deploy this contract to the Stacks blockchain and initialize it to set up the default maintenance thresholds. The deploying address becomes the contract owner with administrative privileges.

## Security Considerations

- All state-changing functions include proper authorization checks
- Input validation prevents invalid data entry
- Status checks prevent duplicate or invalid operations
- The contract owner role provides necessary administrative oversight while preserving user autonomy