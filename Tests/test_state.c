#include <assert.h>
#include <stdio.h>

#include "LBState.h"

// 验证默认阈值触发倒计时。
static void tst_trigger(void) {
    LBState state;
    lb_init(&state, 5, 60);
    assert(state.mode == LBModeHidden);
    assert(!lb_feed(&state, 6, false));
    assert(lb_feed(&state, 5, false));
    assert(state.mode == LBModeCount);
    assert(state.remaining == 60);
    lb_tick(&state);
    assert(!lb_feed(&state, 4, false));
    assert(state.remaining == 59);
}

// 验证倒计时归零后保持提示。
static void tst_hold(void) {
    LBState state;
    lb_init(&state, 5, 10);
    lb_feed(&state, 4, false);
    for (int index = 0; index < 10; index++) assert(lb_tick(&state));
    assert(state.mode == LBModeHold);
    assert(state.remaining == 0);
    assert(!lb_tick(&state));
    lb_feed(&state, 80, false);
    assert(state.mode == LBModeHold);
}

// 验证接通电源是唯一解除条件。
static void tst_charge(void) {
    LBState state;
    lb_init(&state, 10, 30);
    lb_feed(&state, 9, false);
    lb_tick(&state);
    assert(lb_feed(&state, 9, true));
    assert(state.mode == LBModeHidden);
    assert(state.remaining == 30);
}

// 验证非法配置和未知电量边界。
static void tst_bounds(void) {
    LBState state;
    lb_init(&state, -1, 999);
    assert(state.threshold == 1);
    assert(state.duration == 300);
    assert(!lb_feed(&state, -1, false));
    lb_cfg(&state, 99, 0);
    assert(state.threshold == 20);
    assert(state.duration == 10);
    assert(state.remaining == 10);
}

// 验证夜间暂缓时长递减与上限。
static void tst_snz(void) {
    assert(lb_snzdur(0) == 30 * 60);
    assert(lb_snzdur(1) == 10 * 60);
    assert(lb_snzdur(2) == 5 * 60);
    assert(lb_snzdur(3) == 0);
    assert(lb_snzdur(4) == 0);
    assert(lb_snzdur(-1) == 0);
}

// 验证夜间锁定时段判定。
static void tst_nght(void) {
    assert(lb_slplen(LBSlpStart, LBSlpEnd) == 450);
    assert(!lb_chknght(-1, LBSlpStart, LBSlpEnd));
    assert(!lb_chknght(LBMinsDay, LBSlpStart, LBSlpEnd));
    assert(!lb_chknght(LBSlpStart - 1, LBSlpStart, LBSlpEnd));
    assert(lb_chknght(LBSlpStart, LBSlpStart, LBSlpEnd));
    assert(lb_chknght(1439, LBSlpStart, LBSlpEnd));
    assert(lb_chknght(0, LBSlpStart, LBSlpEnd));
    assert(lb_chknght(LBSlpEnd - 1, LBSlpStart, LBSlpEnd));
    assert(!lb_chknght(LBSlpEnd, LBSlpStart, LBSlpEnd));
    assert(!lb_chknght(720, LBSlpStart, LBSlpEnd));

    // 验证自定义时段和最短窗口。
    assert(lb_slplen(540, 555) == 15);
    assert(!lb_chknght(539, 540, 555));
    assert(lb_chknght(540, 540, 555));
    assert(lb_chknght(554, 540, 555));
    assert(!lb_chknght(555, 540, 555));
    assert(lb_slplen(1439, 0) == 1);
    assert(lb_chknght(1439, 1439, 0));
    assert(!lb_chknght(0, 1439, 0));

    // 验证非法时段不会触发。
    assert(lb_slplen(0, 0) == 0);
    assert(lb_slplen(-1, 0) == 0);
    assert(lb_slplen(0, LBMinsDay) == 0);
    assert(!lb_chknght(0, 0, 0));
}

// 验证弹窗显示判定与早晨/暂缓边界条件。
static void tst_shw(void) {
    int start = 22 * 60;
    int end = 8 * 60;
    assert(!lb_shwnght(start - 1, start, end, 1000.0, 0.0));
    assert(!lb_shwnght(end, start, end, 1000.0, 2000.0));
    assert(lb_shwnght(start, start, end, 1000.0, 0.0));
    assert(!lb_shwnght(end - 1, start, end, 1000.0, 1001.0));
    assert(lb_shwnght(end - 1, start, end, 1000.0, 1000.0));
}

// 运行全部状态机测试。
int main(void) {
    tst_trigger();
    tst_hold();
    tst_charge();
    tst_bounds();
    tst_snz();
    tst_nght();
    tst_shw();
    puts("LBState tests passed");
    return 0;
}
