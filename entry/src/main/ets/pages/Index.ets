import { sendCommand, heartbeat, AgvStatus } from './AgvApi';
import { display } from '@kit.ArkUI';
import { window } from '@kit.ArkUI';

@Entry
@Component
struct Index {
  @State connected: boolean = false;
  @State statusText: string = '--';
  @State distanceText: string = '--';
  @State timeText: string = '--';
  @State latencyText: string = '--';
  @State cmdFeedback: string = '就绪';
  @State currentDir: string = 'stop';
  @State forwardPressed: boolean = false;
  @State backwardPressed: boolean = false;
  @State stopPressed: boolean = false;
  private heartbeatTimer: number = -1;
  private stopDebounce: number = 0;

  aboutToAppear(): void {
    this.doHeartbeat();
    this.heartbeatTimer = setInterval(() => { this.doHeartbeat(); }, 2000);
  }

  aboutToDisappear(): void {
    if (this.heartbeatTimer >= 0) clearInterval(this.heartbeatTimer);
  }

  async doHeartbeat(): Promise<void> {
    const s = await heartbeat();
    if (s) {
      this.connected = true;
      this.statusText = s.isRunning ? '行驶中' : '停止';
      this.distanceText = s.currentPosition.toFixed(2) + ' m';
      this.timeText = s.sysTime;
    } else {
      this.connected = false;
    }
  }

  async doCommand(action: string): Promise<void> {
    if (action === this.currentDir) return;
    if (action !== 'stop' && this.stopDebounce > 0) {
      const elapsed = Date.now() - this.stopDebounce;
      if (elapsed < 300) {
        setTimeout(() => { this.doCommand(action); }, 300 - elapsed);
        return;
      }
    }
    if (action === 'stop') this.stopDebounce = Date.now();
    else this.stopDebounce = 0;

    this.currentDir = action;
    const labels: Record<string, string> = { 'forward': '前进', 'backward': '后退', 'stop': '停止' };
    const label = labels[action] || action;
    this.cmdFeedback = label + '中...';
    const t0 = Date.now();
    const result = await sendCommand(action);
    this.latencyText = (Date.now() - t0) + 'ms';
    this.cmdFeedback = label + ' ' + result;
  }

  build() {
    Column() {
      // Status card
      Column() {
        Text('AGV 状态')
          .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#58A6FF')
        Divider().color('#21262D').margin({ top: 6, bottom: 6 })
        Row() {
          Text('连接').fontSize(13).fontColor('#8B949E')
          Text(this.connected ? '已连接' : '断连').fontSize(13).fontColor(this.connected ? '#3FB950' : '#F85149').fontWeight(FontWeight.Medium)
        }.width('100%').justifyContent(FlexAlign.SpaceBetween).padding({ top: 2, bottom: 2 })

        Row() {
          Text('运行').fontSize(13).fontColor('#8B949E')
          Text(this.statusText).fontSize(13).fontColor(this.statusText === '行驶中' ? '#3FB950' : '#8B949E').fontWeight(FontWeight.Medium)
        }.width('100%').justifyContent(FlexAlign.SpaceBetween).padding({ top: 2, bottom: 2 })

        Row() {
          Text('距离').fontSize(13).fontColor('#8B949E')
          Text(this.distanceText).fontSize(13).fontColor('#C9D1D9').fontWeight(FontWeight.Medium)
        }.width('100%').justifyContent(FlexAlign.SpaceBetween).padding({ top: 2, bottom: 2 })

        Row() {
          Text('时间').fontSize(13).fontColor('#8B949E')
          Text(this.timeText).fontSize(13).fontColor('#C9D1D9').fontWeight(FontWeight.Medium)
        }.width('100%').justifyContent(FlexAlign.SpaceBetween).padding({ top: 2, bottom: 2 })

        Row() {
          Text('网络').fontSize(13).fontColor('#8B949E')
          Text(this.latencyText).fontSize(13).fontColor(Number.parseInt(this.latencyText) < 100 ? '#3FB950' : '#D2991D').fontWeight(FontWeight.Medium)
        }.width('100%').justifyContent(FlexAlign.SpaceBetween).padding({ top: 2, bottom: 2 })

        Row() {
          Text('指令').fontSize(13).fontColor('#8B949E')
          Text(this.cmdFeedback).fontSize(13).fontColor(this.cmdFeedback.includes('Error') ? '#F85149' : '#C9D1D9').fontWeight(FontWeight.Medium)
        }.width('100%').justifyContent(FlexAlign.SpaceBetween).padding({ top: 2, bottom: 2 })
        Divider().color('#21262D').margin({ top: 6, bottom: 6 })
        Text('按住前进/后退 = 移动\n松开 = 自动停止')
          .fontSize(10).fontColor('#484F58')
      }
      .width('100%')
      .backgroundColor('#161B22')
      .borderRadius(12)
      .padding(16)
      .margin({ bottom: 12 })

      // Buttons
      Column() {
        // Forward
        Button('前进\n按住不放')
          .type(ButtonType.Normal)
          .fontSize(32).fontWeight(FontWeight.Bold)
          .width('100%').height(0).layoutWeight(1)
          .borderRadius(16)
          .backgroundColor(this.forwardPressed ? '#238636' : '#23863626')
          .fontColor(this.forwardPressed ? '#FFFFFF' : '#238636')
          .border(this.forwardPressed ? {} : { width: 2, color: '#23863666' })
          .margin({ bottom: 6 })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.forwardPressed = true;
              this.doCommand('forward');
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              this.forwardPressed = false;
              this.doCommand('stop');
            }
          })

        // Stop
        Button('停止\n点一下')
          .type(ButtonType.Normal)
          .fontSize(28).fontWeight(FontWeight.Bold)
          .width('100%').height(0).layoutWeight(0.6)
          .borderRadius(16)
          .backgroundColor(this.stopPressed ? '#DA3633' : '#DA363326')
          .fontColor(this.stopPressed ? '#FFFFFF' : '#DA3633')
          .border(this.stopPressed ? {} : { width: 2, color: '#DA363366' })
          .margin({ bottom: 6 })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.stopPressed = true;
              this.doCommand('stop');
            } else {
              this.stopPressed = false;
            }
          })

        // Backward
        Button('后退\n按住不放')
          .type(ButtonType.Normal)
          .fontSize(32).fontWeight(FontWeight.Bold)
          .width('100%').height(0).layoutWeight(1)
          .borderRadius(16)
          .backgroundColor(this.backwardPressed ? '#D2991D' : '#D2991D26')
          .fontColor(this.backwardPressed ? '#FFFFFF' : '#D2991D')
          .border(this.backwardPressed ? {} : { width: 2, color: '#D2991D66' })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.backwardPressed = true;
              this.doCommand('backward');
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              this.backwardPressed = false;
              this.doCommand('stop');
            }
          })
      }
      .width('100%').layoutWeight(1)
    }
    .width('100%').height('100%')
    .padding(16)
    .backgroundColor('#0D1117')
  }
}
