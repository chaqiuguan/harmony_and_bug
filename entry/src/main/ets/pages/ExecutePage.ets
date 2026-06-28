import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import {
  heartbeat, sendCommand, endTask, AgvStatus,
  fetchFlawList, fetchTaskDetail, AgvFlaw, AgvTask
} from './AgvApi';

class ExecParams {
  taskId: number = 0;
  taskCode: string = '';

  constructor(tid: number, tcode: string) {
    this.taskId = tid;
    this.taskCode = tcode;
  }
}

@Entry
@Component
struct ExecutePage {
  @State taskId: number = 0;
  @State taskCode: string = '---';
  @State taskTrip: string = '100';
  // Video
  @State activeCam: number = 0;
  // Status
  @State sysTime: string = '--';
  @State isRunning: boolean = false;
  @State distance: string = '0.00';
  @State progressPercent: number = 0;
  @State connected: boolean = false;
  // Flaws
  @State flaws: AgvFlaw[] = [];
  @State totalFlaws: number = 0;
  @State confirmedFlaws: number = 0;
  @State unconfirmedFlaws: number = 0;
  // Controls
  @State moveDir: string = 'stop';
  @State forwardPressed: boolean = false;
  @State backwardPressed: boolean = false;
  // Timer
  private pollTimer: number = -1;
  private stopDebounce: number = 0;

  aboutToAppear(): void {
    const p = router.getParams() as ExecParams;
    if (p && p.taskId > 0) {
      this.taskId = p.taskId;
      this.taskCode = p.taskCode || '---';
    }
    this.loadTaskInfo();
    this.doPoll();
    this.pollTimer = setInterval(() => { this.doPoll(); }, 2000);
  }

  aboutToDisappear(): void {
    if (this.pollTimer >= 0) { clearInterval(this.pollTimer); }
  }

  async loadTaskInfo(): Promise<void> {
    if (this.taskId <= 0) return;
    const task = await fetchTaskDetail(this.taskId);
    if (task.taskTrip && task.taskTrip !== '') this.taskTrip = task.taskTrip;
    if (task.taskCode && task.taskCode !== '') this.taskCode = task.taskCode;
  }

  async doPoll(): Promise<void> {
    const s = await heartbeat();
    if (s) {
      this.connected = true;
      this.sysTime = s.sysTime;
      this.isRunning = s.isRunning;
      this.distance = s.currentPosition.toFixed(2);
      const total = parseFloat(this.taskTrip);
      if (total > 0) this.progressPercent = Math.min(s.currentPosition / total * 100, 100);
    } else {
      this.connected = false;
    }
    if (this.taskId > 0) {
      const rows = await fetchFlawList(this.taskId);
      const filtered: AgvFlaw[] = [];
      for (let i = 0; i < rows.length; i++) {
        if (rows[i].taskId === this.taskId) filtered.push(rows[i]);
      }
      this.flaws = filtered;
      this.totalFlaws = filtered.length;
      let cf = 0; let uf = 0;
      for (let i = 0; i < filtered.length; i++) {
        if (filtered[i].confirmed) cf++; else uf++;
      }
      this.confirmedFlaws = cf;
      this.unconfirmedFlaws = uf;
    }
  }

  switchCam(index: number): void { this.activeCam = index; }

  getCamLabel(): string {
    const labels = ['摄像头1', '摄像头2', '摄像头3', '摄像头4'];
    return labels[this.activeCam];
  }

  async doCommand(action: string): Promise<void> {
    if (action === this.moveDir) return;
    if (action !== 'stop' && this.stopDebounce > 0) {
      const elapsed = Date.now() - this.stopDebounce;
      if (elapsed < 300) { setTimeout(() => { this.doCommand(action); }, 300 - elapsed); return; }
    }
    if (action === 'stop') this.stopDebounce = Date.now();
    else this.stopDebounce = 0;
    this.moveDir = action;
    await sendCommand(action);
  }

  async onComplete(): Promise<void> {
    const ok = await endTask(this.taskId, false);
    if (ok) {
      promptAction.showToast({ message: '巡检已完成', duration: 1500 });
      if (this.pollTimer >= 0) clearInterval(this.pollTimer);
      router.back();
    } else { promptAction.showToast({ message: '操作失败', duration: 1500 }); }
  }

  async onAbort(): Promise<void> {
    const ok = await endTask(this.taskId, true);
    if (ok) {
      promptAction.showToast({ message: '巡检已中止', duration: 1500 });
      if (this.pollTimer >= 0) clearInterval(this.pollTimer);
      router.back();
    } else { promptAction.showToast({ message: '操作失败', duration: 1500 }); }
  }

  build() {
    Column() {
      // ===== Breadcrumb =====
      Row() {
        Text('地铁隧道巡线车智能巡检系统').fontSize(12).fontColor('#909399')
        Text(' / ').fontSize(12).fontColor('#C0C4CC')
        Text('任务列表').fontSize(12).fontColor('#909399')
        Text(' / ').fontSize(12).fontColor('#C0C4CC')
        Text('任务巡视').fontSize(12).fontColor('#303133').fontWeight(FontWeight.Medium)
      }.width('100%').padding({ left: 20, top: 12, bottom: 12 }).backgroundColor('#FFFFFF')

      // ===== Main: Video + Sidebar =====
      Row() {
        // ------ Left: Video + Scale ------
        Column() {
          // Video area
          Stack() {
            Column() {
              Text('实时视频流').fontSize(14).fontColor('#CCCCCC')
              Text(this.getCamLabel()).fontSize(12).fontColor('#999999').margin({ top: 8 })
            }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor('#000000')

            // Cam label overlay
            Text(this.getCamLabel())
              .fontSize(10).fontColor('#FFFFFF')
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              .backgroundColor('rgba(0,0,0,0.7)').borderRadius(4)
              .position({ x: 8, y: 8 })
          }
          .width('100%').height(0).layoutWeight(1).borderRadius(6).clip(true)

          // Camera switch
          Row() {
            ForEach(['摄像头1', '摄像头2', '摄像头3', '摄像头4'], (label: string, index: number) => {
              Text(label)
                .fontSize(12).padding({ left: 14, right: 14, top: 5, bottom: 5 })
                .backgroundColor(this.activeCam === index ? '#409EFF' : '#FFFFFF')
                .fontColor(this.activeCam === index ? '#FFFFFF' : '#606266')
                .border({ width: 1, color: this.activeCam === index ? '#409EFF' : '#DCDFE6', radius: 4 })
                .margin({ right: 4 })
                .onClick(() => { this.switchCam(index); })
            })
          }.width('100%').justifyContent(FlexAlign.Center).padding({ top: 8, bottom: 4 })

          // Scale bar
          Column() {
            Stack() {
              Row() {
                Text('0m').fontSize(10).fontColor('#909399'); Blank()
                Text(this.taskTrip + 'm').fontSize(10).fontColor('#909399')
              }.width('100%').position({ y: -14 })

              // Track
              Row() {
                Row().width(this.progressPercent + '%').height(4).backgroundColor('#409EFF').borderRadius(2)
              }.width('100%').height(4).backgroundColor('#DCDFE6').borderRadius(2)

              // AGV marker
              Text('AGV').fontSize(14)
                .position({ y: -6 })
                .position({ x: this.progressPercent + '%' })
                .translate({ x: '-50%', y: 0 })
            }.width('100%')
          }.width('100%').padding({ left: 24, right: 24, top: 12, bottom: 12 })
        }
        .layoutWeight(1).height('100%').padding(12)

        // ------ Right: Sidebar 300px ------
        Column() {
          // Control panel
          Column() {
            Text('控制台').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#303133')
              .padding({ top: 10, bottom: 10, left: 14, right: 14 })
              .width('100%').backgroundColor('#FAFAFA')
              .border({ width: { bottom: 1 }, color: '#EBEEF5' })

            Row() {
              Button('完成巡检').fontSize(11).backgroundColor('#67C23A').fontColor('#FFFFFF').borderRadius(4)
                .padding({ left: 14, right: 14, top: 6, bottom: 6 })
                .onClick(() => { this.onComplete(); })
              Button('中止巡检').fontSize(11).backgroundColor('#F56C6C').fontColor('#FFFFFF').borderRadius(4)
                .padding({ left: 14, right: 14, top: 6, bottom: 6 }).margin({ left: 6 })
                .onClick(() => { this.onAbort(); })
            }.padding(12).justifyContent(FlexAlign.Center)
          }
          .width('100%').backgroundColor('#FFFFFF').borderRadius(6).border({ width: 1, color: '#EBEEF5' }).clip(true)
          .margin({ bottom: 10 })

          // Vehicle status
          Column() {
            Row() {
              Text('车辆状态').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#303133')
              Blank()
              Row() {
                Button('后退').fontSize(10).height(28).padding({ left: 8, right: 8 })
                  .backgroundColor(this.moveDir === 'backward' ? '#E6A23C' : '#FFFFFF')
                  .fontColor(this.moveDir === 'backward' ? '#FFFFFF' : '#606266')
                  .border({ width: 1, color: '#DCDFE6', radius: 3 })
                  .onTouch((event: TouchEvent) => {
                    if (event.type === TouchType.Down) { this.forwardPressed = false; this.backwardPressed = true; this.doCommand('backward'); }
                    else { this.backwardPressed = false; this.doCommand('stop'); }
                  })
                Button('停止').fontSize(10).height(28).padding({ left: 8, right: 8 })
                  .backgroundColor(this.moveDir === 'stop' ? '#F56C6C' : '#FFFFFF')
                  .fontColor(this.moveDir === 'stop' ? '#FFFFFF' : '#606266')
                  .border({ width: 1, color: '#DCDFE6', radius: 3 }).margin({ left: 3, right: 3 })
                  .onClick(() => { this.doCommand('stop'); })
                Button('前进').fontSize(10).height(28).padding({ left: 8, right: 8 })
                  .backgroundColor(this.moveDir === 'forward' ? '#67C23A' : '#FFFFFF')
                  .fontColor(this.moveDir === 'forward' ? '#FFFFFF' : '#606266')
                  .border({ width: 1, color: '#DCDFE6', radius: 3 })
                  .onTouch((event: TouchEvent) => {
                    if (event.type === TouchType.Down) { this.backwardPressed = false; this.forwardPressed = true; this.doCommand('forward'); }
                    else { this.forwardPressed = false; this.doCommand('stop'); }
                  })
              }
            }.width('100%').padding({ top: 10, bottom: 10, left: 14, right: 14 })
            .backgroundColor('#FAFAFA').border({ width: { bottom: 1 }, color: '#EBEEF5' })

            Column() {
              this.sideRow('任务编号', this.taskCode)
              this.sideRow('系统时间', this.sysTime)
              this.sideRow('已行驶距离', this.distance + ' 米')
              this.sideRow('故障总计', '' + this.totalFlaws)
              this.sideRow('已确定故障', '' + this.confirmedFlaws, '#F56C6C')
              this.sideRow('疑似故障', '' + this.unconfirmedFlaws, '#E6A23C')
            }.padding(12)
          }
          .width('100%').backgroundColor('#FFFFFF').borderRadius(6).border({ width: 1, color: '#EBEEF5' }).clip(true)
          .margin({ bottom: 10 })

          // Flaw history
          Column() {
            Text('故障历史').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#303133')
              .padding({ top: 10, bottom: 10, left: 14, right: 14 })
              .width('100%').backgroundColor('#FAFAFA')
              .border({ width: { bottom: 1 }, color: '#EBEEF5' })

            if (this.flaws.length === 0) {
              Text('暂无数据').fontSize(11).fontColor('#909399').padding(16).width('100%').textAlign(TextAlign.Center)
            } else {
              List() {
                ForEach(this.flaws.slice(0, 10), (f: AgvFlaw) => {
                  ListItem() {
                    Row() {
                      Text(f.flawName || '--').fontSize(11).fontColor('#303133').width(80).maxLines(1)
                      Text(f.flawType || '--').fontSize(11).fontColor('#606266').width(60)
                      Text((f.flawDistance || 0).toFixed(2) + 'm').fontSize(11).fontColor('#909399').width(55)
                    }.width('100%').padding({ top: 5, bottom: 5, left: 14, right: 14 })
                    .border({ width: { bottom: 1 }, color: '#F5F5F5' })
                  }
                })
              }.layoutWeight(1).scrollBar(BarState.Off)
            }
          }
          .width('100%').layoutWeight(1).backgroundColor('#FFFFFF').borderRadius(6)
          .border({ width: 1, color: '#EBEEF5' }).clip(true)
        }
        .width(300).padding(12).backgroundColor('#F0F2F5')
      }
      .layoutWeight(1)
    }
    .width('100%').height('100%').backgroundColor('#F0F2F5')
  }

  @Builder sideRow(lbl: string, val: string, valColor?: string) {
    Row() {
      Text(lbl).fontSize(11).fontColor('#909399').width(80)
      Text(val).fontSize(11).fontColor(valColor || '#303133').fontWeight(FontWeight.Medium)
    }.width('100%').padding({ top: 3, bottom: 3 })
    .border({ width: { bottom: 1 }, color: 'rgba(0,0,0,0.03)' })
  }
}
