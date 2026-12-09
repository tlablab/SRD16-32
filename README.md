# SRD16-32 SoC

I'll write a proper README later.

As of now:
ISA: SRD32IM, a reduced RV32IM ISA, document will be added later.
ABI: I'll add a document for this later.
File structure is a total mess, my apologies. Top module: [src/SRD-G1/srd16_gpu_top.sv]

# Overall architecture: 
## CPU: SRD16-32
- 5 stage in-order pipeline (fetch, decode, execute, memory, write-back)
- 32-bit, 16 registers.
- It has the `SYSTEM` opcode, three system registers and vectored interrupt controls.

## GPU: SRD-G1
Not very developed. I'm currently working on a full compute core and an expanded raster core. 
I'll be moving away from I2C and will be working with HDMI and using DDR3 instead of BRAM for a frame buffer.
- Display list rasteriser.
- Double buffered framebuffer.
## Peripherals
Four 8-bit GPIO ports, two timers, UART, and interrupt controller.

# Future plans
Currently runs on a GOWIN Tang Nano 9K.
SoC will be ported over to an ALINX AX7A200 (Artix-7 XC7A200T).
CPU will stay pretty much identical, maybe a proper caching system and the ability to use DDR memory but for now using BRAM as IMEM and DMEM.
GPU will be the largest change: expanded raster core and compute core.
## GPU Compute Core
- INT+FP compute lanes
- DOT4 engine
- Matrix engine
- Special funcs (reciprocal/inverse sqrt)

2 Compute clusters each with 2 cores, each core has one DOT4 engine, one special function unit, one 4x4 matrix engine and eight int+fp lanes. 
Each core will have 4KiB of IMEM, it will hold a context table, scheduler and scoreboard, predicate control + lane-group sequencing (16 threads -> 2 groups over 8 lanes), register file (8 banks), operand collection, writeback+barrier completion tracking, shared arithmetic interface, load-store-unit, and a scratchpad (16KiB, two 8KiB regions, DMA+EX overlap).
## GPU Geometry and Rasterisation
# Geometry:
- Vertex fetch
1. Primitive creation
2. Clipping
3. Perspective division
4. Viewport transform
5. Raster core
6. Fragment batcher
7. Work distributor -> Compute clusters
8. Compute clusters -> pixel backend
9. Depth test
10. Blend colour + depth writes
11. 4x MSAA resolve
12. Post-processing -> memory+scanout -> HDMI out.


# Demos and testing

I'd like to give special thanks to my paid intern Claude for producing demo programs for me (I genuinely cannot be bothered to write those). Some tests programs were written by me to begin with but beyond a certain point I let Claude/Chatgpt enjoy itself and write those. 
Simulations and testing: some random tests and the test directory should show all of the tests that I've done to make sure functionality is correct.
I'm not listing all tests done as that would take too long, maybe when I make a better README later on.
