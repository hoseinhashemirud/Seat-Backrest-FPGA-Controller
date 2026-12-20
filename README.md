# ARTIN 7
### FPGA-Based Brushed DC Motor Control System

**ARTIN 7** is an FPGA-based motor control project designed for a motorized aircraft seat-backrest adjustment concept. The system uses a Xilinx Spartan-3E FPGA to implement motion profiling, position and speed control, encoder feedback, PWM motor driving, and fault management.

The project demonstrates the design and integration of digital control systems using Verilog HDL.

---

## 1. Hardware Platform

| Component | Model | Specifications |
|---|---|---|
| FPGA Development Board | X3250E WireFrame | Spartan-3E development board |
| FPGA | Xilinx XC3S250E-4VQG100I | VQG100, speed grade -4, Industrial |
| Clock Oscillator | DSO221SR | 25 MHz |
| DC Motor | Portescap 25GT2R82-230E.1 | 24 V, 10,000 RPM no-load |
| Motor Driver | Cytron MD20A | 20 A H-bridge, 6–30 V |

---

## 2. System Specifications

| Parameter | Value |
|---|---:|
| FPGA clock frequency | 25 MHz |
| Communication interface | UART |
| UART baud rate | 115200 bps |
| UART configuration | 8-N-1 |
| PWM frequency | 20 kHz |
| Maximum commanded position | 45° |
| Target adjustment time | 5 seconds |
| Motion profile | Triangular velocity profile |
| Position control frequency | 20 Hz |
| Speed measurement frequency | 10 Hz |

---

## 3. System Architecture

The control system consists of interconnected digital modules.

```text
              UART Interface
                    |
                    v
             Command Decoder
                    |
                    v
              Motion Profile
                    |
                    v
             Position Controller
                    |
                    v
              Speed Controller
                    |
                    v
               PWM Generator
                    |
                    v
              Motor Driver
                    |
                    v
                DC Motor
                    |
                    v
             Mechanical System
                    |
                    v
             Encoder Feedback
                    |
          +---------+---------+
          |                   |
          v                   v
   Position Calculator  Speed Calculator
          |                   |
          +---------+---------+
                    |
               Feedback Loop
```

A separate fault-management system supervises the operation and inhibits motor driving when a fault is detected.

---

## 4. Control System

### Motion Profile

The system implements a symmetric triangular velocity profile for a 45-degree movement completed in five seconds.

- Acceleration phase: 2.5 seconds
- Deceleration phase: 2.5 seconds
- Peak velocity: 3 RPM
- Average velocity: 1.5 RPM

The motion profile generates position and speed references for the control loops.

### Position Controller

The position controller compares the reference position with the measured position and generates a speed correction.

### Speed Controller

The speed controller uses a PI-based control structure to regulate motor speed.

### PWM Generation

The PWM generator produces a 20 kHz signal to control the motor driver.

---

## 5. Communication Interface

The system uses UART communication with the following configuration:

- Baud rate: 115200
- Data bits: 8
- Parity: None
- Stop bits: 1

Supported commands:

| Command | Function |
|---|---|
| `I` | Move inward to 0° |
| `O` | Move outward to 45° |
| `S` | Stop movement |
| `Z` | Set current encoder position as zero |
| `R` | Rearm the fault-management system |

Invalid commands trigger fault handling.

---

## 6. Fault Management and Protection

The design includes digital fault-management mechanisms:

- Emergency-stop detection
- Invalid-command detection
- Encoder timeout detection
- Position-limit monitoring
- Latched fault handling
- Controlled fault rearming
- PWM inhibition during fault conditions
- Motor direction-change protection

The emergency-stop logic in the RTL is not a substitute for an independent hardware emergency-stop circuit.

---

## 7. Verilog Modules

The project is organized into modular Verilog HDL components.

| Module | Description |
|---|---|
| `top.v` | Top-level system integration |
| `uart_receiver.v` | UART receiver |
| `command_decoder.v` | Command interpretation |
| `encoder_decoder.v` | Quadrature encoder decoding |
| `position_calculator.v` | Position estimation |
| `speed_calculator.v` | Motor speed estimation |
| `motion_profile.v` | Triangular motion-profile generation |
| `position_controller.v` | Position control |
| `speed_controller.v` | PI-based speed control |
| `pwm_generator.v` | PWM signal generation |
| `motor_drive.v` | Motor driver control and interlocking |
| `fault_manager.v` | Fault detection and management |
| `control_timing.v` | Control-loop timing generation |

---

## 8. Development and Simulation Tools

The project was developed using an open-source FPGA development workflow.

- **Verilog HDL** — RTL design
- **Icarus Verilog** — Simulation
- **GTKWave** — Waveform inspection
- **Yosys** — Logic synthesis and structural checking
- **Ubuntu Linux** — Development environment

---

## 9. Verification Status

The integrated simulation testbench has successfully passed the following functional tests:

- Position initialization
- Initial motor-stopped detection
- Outward movement command
- Motion-profile midpoint verification
- Peak speed verification
- Five-second profile completion
- Automatic position-based stopping
- Invalid-command fault detection
- PWM inhibition during faults
- Fault rearming
- Emergency-stop response

**Integrated simulation result: ALL TESTS PASSED.**

---

## 10. Project Status and Limitations

The RTL implementation and integrated functional simulation are complete.

The following activities have not been established as completed:

- FPGA programming and physical hardware testing
- Physical motor-control validation
- FPGA timing closure and pin-level electrical verification
- Aviation qualification and certification

Some hardware-related parameters, including encoder scaling, remain provisional and require confirmation against the actual hardware before physical operation.

The project is an engineering prototype and is not certified or approved for aircraft installation.

---

## 11. Project Objectives

ARTIN 7 demonstrates the practical application of FPGA technology in:

- Digital motor-control architecture
- Closed-loop position and speed regulation
- Motion-profile generation
- Encoder-based feedback systems
- PWM motor control
- UART-based command interfaces
- Fault detection and management
- Modular RTL design and functional verification

---

**ARTIN 7 — FPGA-Based Motion Control**

*Designed and developed using Verilog HDL and open-source FPGA tools.*
