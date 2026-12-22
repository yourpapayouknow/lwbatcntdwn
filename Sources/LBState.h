#ifndef LBSTATE_H
#define LBSTATE_H

#include <stdbool.h>

typedef enum {
    LBModeHidden = 0,
    LBModeCount = 1,
    LBModeHold = 2,
} LBMode;

typedef struct {
    int threshold;
    int duration;
    int remaining;
    LBMode mode;
} LBState;

// 定义一天的分钟数和默认睡眠时段。
enum {
    LBMinsDay = 24 * 60,
    LBSlpStart = 23 * 60 + 30,
    LBSlpEnd = 7 * 60,
};

// 初始化低电量状态。
void lb_init(LBState *state, int threshold, int duration);

// 更新阈值和倒计时配置。
void lb_cfg(LBState *state, int threshold, int duration);

// 根据电量和充电状态推进提示状态。
bool lb_feed(LBState *state, int percent, bool charging);

// 推进一秒倒计时。
bool lb_tick(LBState *state);

// 获取夜间暂缓时长秒数。
int lb_snzdur(int count);

// 计算睡眠时段的分钟数。
int lb_slplen(int start, int end);

// 检查当天分钟数是否属于睡眠时段。
bool lb_chknght(int minute, int start, int end);

// 判定是否应显示夜间锁定弹窗。
bool lb_shwnght(int minute, int start, int end, double now, double expire);

#endif

