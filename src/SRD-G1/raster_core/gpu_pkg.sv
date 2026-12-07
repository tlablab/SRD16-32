package gpu_pkg;

    localparam int FB_W = 128;
    localparam int FB_H = 64;

    localparam int XW = 10;
    localparam int YW = 10;

    localparam int CW = 12;
    localparam int EW = 32;

    typedef struct packed {
        logic [XW-1:0] x;
        logic [YW-1:0] y;
    } fragment_t;

    typedef struct packed {
        logic signed [CW-1:0] x;
        logic signed [CW-1:0] y;
    } vertex_t;

    typedef struct {
        logic signed [EW-1:0] e0 [3];
        logic signed [EW-1:0] a  [3];
        logic signed [EW-1:0] b  [3];
        logic [XW-1:0]        min_x, max_x;
        logic [YW-1:0]        min_y, max_y;
        logic                 empty;
    } tri_setup_t;

    typedef enum logic [3:0] {
        CMD_NOP      = 4'h0,
        CMD_LINE     = 4'h1,
        CMD_TRI      = 4'h2,
        CMD_DISPATCH = 4'h8
    } cmd_op_e;

endpackage