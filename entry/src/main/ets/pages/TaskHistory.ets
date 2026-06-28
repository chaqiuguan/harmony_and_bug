import { router } from '@kit.ArkUI';
import { fetchFlawList, fetchTaskDetail, AgvFlaw, AgvTask } from './AgvApi';

const IMG_BASE = 'http://192.168.2.57';

class HistParams {
  id: number = 0;
  taskCode: string = '';
}

@Entry
@Component
struct TaskHistoryPage {
  @State taskId: number = 0;
  @State taskCode: string = '--';
  // Task info
  @State tCode: string = '--';
  @State tName: string = '--';
  @State tPos: string = '--';
  @State tTrip: string = '--';
  @State tCreator: string = '--';
  @State tExecutor: string = '--';
  @State tExecTime: string = '--';
  @State tEndTime: string = '--';
  @State tStatus: string = '--';
  @State tRound: string = '--';
  @State tRemark: string = '--';
  // Flaw table
  @State flaws: AgvFlaw[] = [];
  // Image
  @State selectedFlaw: AgvFlaw | null = null;
  @State imageUrl: string = '';

  aboutToAppear(): void {
    const p = router.getParams() as HistParams;
    if (p && p.id > 0) {
      this.taskId = p.id;
      this.taskCode = p.taskCode || '--';
      this.loadData();
    }
  }

  async loadData(): Promise<void> {
    const task = await fetchTaskDetail(this.taskId);
    this.tCode = task.taskCode || '--';
    this.tName = task.taskName || '--';
    this.tPos = task.startPos || '--';
    this.tTrip = task.taskTrip || '--';
    this.tCreator = task.creator || '--';
    this.tExecutor = task.executor || '--';
    this.tExecTime = task.execTime || '--';
    this.tEndTime = task.endTime || '--';
    this.tStatus = task.taskStatus || '--';
    this.tRound = task.round ? '' + task.round : '--';
    this.tRemark = task.remark || '--';

    const rows = await fetchFlawList(this.taskId);
    // Client-side filter
    const filtered: AgvFlaw[] = [];
    for (let i = 0; i < rows.length; i++) {
      if (rows[i].taskId === this.taskId) filtered.push(rows[i]);
    }
    this.flaws = filtered;
    if (filtered.length > 0) this.selectFlaw(filtered[0]);
  }

  selectFlaw(f: AgvFlaw): void {
    this.selectedFlaw = f;
    if (f.flawImageUrl) {
      this.imageUrl = IMG_BASE + f.flawImageUrl;
    } else {
      this.imageUrl = '';
    }
  }

  getStatusColor(s: string): string {
    if (s === '待巡视') return '#D2991D'; if (s === '巡视中') return '#409EFF';
    if (s === '待上传') return '#909399'; if (s === '已完成') return '#67C23A';
    return '#909399';
  }

  build() {
    Column() {
      // Breadcrumb
      Row() {
        Text('系统').fontSize(12).fontColor('#909399').onClick(() => { router.back(); })
        Text(' / ').fontSize(12).fontColor('#C0C4CC')
        Text('任务列表').fontSize(12).fontColor('#909399').onClick(() => { router.back(); })
        Text(' / ').fontSize(12).fontColor('#C0C4CC')
        Text('巡视历史').fontSize(12).fontColor('#303133').fontWeight(FontWeight.Medium)
      }.width('100%').padding({ left: 20, top: 12, bottom: 12 }).backgroundColor('#FFFFFF')

      // Title bar
      Row() {
        Button('返回任务列表').fontSize(12).height(30).backgroundColor('#FFFFFF')
          .border({ width: 1, color: '#DCDFE6', radius: 4 }).padding({ left: 12, right: 12 })
          .onClick(() => { router.back(); })
        Text(this.tName || this.taskCode).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#303133').margin({ left: 12 })
        Text(this.tStatus).fontSize(11).fontColor('#FFFFFF')
          .padding({ left: 8, right: 8, top: 2, bottom: 2 })
          .backgroundColor(this.getStatusColor(this.tStatus)).borderRadius(10).margin({ left: 8 })
      }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 }).backgroundColor('#FFFFFF')

      // Main layout
      Row() {
        // ------ Left: Image + Scale ------
        Column() {
          // Image area
          Stack() {
            if (this.imageUrl) {
              Image(this.imageUrl)
                .width('100%').height('100%').objectFit(ImageFit.Contain)
            } else {
              Column() {
                Text('📷').fontSize(48)
                Text('点击下方缺陷行查看现场照片').fontSize(13).fontColor('#909399').margin({ top: 8 })
              }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor('#1A1A2E')
            }

            // Info overlay
            if (this.selectedFlaw) {
              Text(this.selectedFlaw.flawName + ' | ' + this.selectedFlaw.flawDistance + 'm | ' + this.selectedFlaw.createTime)
                .fontSize(9).fontColor('#CCCCCC')
                .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                .backgroundColor('rgba(0,0,0,0.7)').borderRadius(4)
                .position({ x: 8, y: 8 })
            }
          }
          .width('100%').height(0).layoutWeight(1).backgroundColor('#000').borderRadius(6)

          // Scale bar
          Column() {
            Row() {
              Text('0m').fontSize(10).fontColor('#909399'); Blank()
              Text(this.tTrip + 'm').fontSize(10).fontColor('#909399')
            }.width('100%').margin({ bottom: 2 })
            Row() {
              Row().width('100%').height(4).backgroundColor('#409EFF').borderRadius(2)
            }.width('100%').height(4).backgroundColor('#DCDFE6').borderRadius(2)
          }.width('100%').padding({ left: 24, right: 24, top: 12, bottom: 12 })
        }
        .layoutWeight(1).height('100%').padding(12)

        // ------ Right: Task Info ------
        Column() {
          // Task info card
          Column() {
            Row() {
              Text('任务信息').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#303133')
              Blank()
              Text(this.tStatus).fontSize(11).fontColor(this.getStatusColor(this.tStatus))
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .border({ width: 1, color: this.getStatusColor(this.tStatus) + '66', radius: 3 })
            }.width('100%').padding({ top: 10, bottom: 10, left: 14, right: 14 })
            .backgroundColor('#FAFAFA').border({ width: { bottom: 1 }, color: '#EBEEF5' })

            Column() {
              this.infoRow('任务编号', this.tCode)
              this.infoRow('任务名称', this.tName)
              this.infoRow('起始地点', this.tPos)
              this.infoRow('任务距离', this.tTrip === '--' ? '--' : this.tTrip + ' 米')
              this.infoRow('创建人', this.tCreator)
              this.infoRow('执行人', this.tExecutor)
              this.infoRow('执行时间', this.tExecTime)
              this.infoRow('完成时间', this.tEndTime)
              this.infoRow('巡视轮次', this.tRound)
              this.infoRow('备注', this.tRemark)
            }.padding(12)
          }
          .width('100%').backgroundColor('#FFFFFF').borderRadius(6).border({ width: 1, color: '#EBEEF5' }).clip(true)

          Button('返回任务列表').fontSize(12).width('100%').height(36).margin({ top: 8 })
            .backgroundColor('#FFFFFF').fontColor('#606266')
            .border({ width: 1, color: '#DCDFE6', radius: 4 })
            .onClick(() => { router.back(); })

          // Flaw stats
          Column() {
            Text('缺陷统计').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#303133')
              .padding({ top: 10, bottom: 10, left: 14, right: 14 }).width('100%')
              .backgroundColor('#FAFAFA').border({ width: { bottom: 1 }, color: '#EBEEF5' })

            List() {
              ForEach(this.flaws.slice(0, 15), (f: AgvFlaw) => {
                ListItem() {
                  Row() {
                    Text(f.flawName || '--').fontSize(11).fontColor('#303133').width(80).maxLines(1)
                    Text(f.flawType || '--').fontSize(11).fontColor('#606266').width(56)
                    Text(f.confirmed ? '已确认' : '待确认').fontSize(10)
                      .fontColor(f.confirmed ? '#67C23A' : '#E6A23C')
                  }.width('100%').padding({ top: 5, bottom: 5, left: 14, right: 14 })
                  .border({ width: { bottom: 1 }, color: '#F5F5F5' })
                }
              })
            }.layoutWeight(1)
          }
          .width('100%').layoutWeight(1).margin({ top: 8 })
          .backgroundColor('#FFFFFF').borderRadius(6).border({ width: 1, color: '#EBEEF5' }).clip(true)
        }
        .width(300).padding(12).backgroundColor('#F0F2F5')
      }
      .layoutWeight(1)

      // ===== Bottom: Full-width flaw detail table =====
      Column() {
        Row() {
          Text('缺陷记录（' + this.flaws.length + ' 条）').fontSize(14).fontWeight(FontWeight.Bold).fontColor('#303133')
          Text('  等级/长度/面积/数量暂不返回').fontSize(10).fontColor('#909399')
        }.width('100%').padding({ top: 8, bottom: 8, left: 16, right: 16 })
        .backgroundColor('#FFFFFF').border({ width: { bottom: 1 }, color: '#EBEEF5' })

        // Table header
        Row() {
          Text('序号').fontSize(11).fontColor('#909399').width(36).textAlign(TextAlign.Center)
          Text('缺陷名称').fontSize(11).fontColor('#909399').width(90)
          Text('缺陷类型').fontSize(11).fontColor('#909399').width(80)
          Text('等级').fontSize(11).fontColor('#909399').width(50).textAlign(TextAlign.Center)
          Text('距离(m)').fontSize(11).fontColor('#909399').width(60)
          Text('确认').fontSize(11).fontColor('#909399').width(60)
          Text('描述').fontSize(11).fontColor('#909399').width(100)
          Text('发现时间').fontSize(11).fontColor('#909399').width(120)
        }.width('100%').padding({ top: 5, bottom: 5, left: 8, right: 8 }).backgroundColor('#FAFAFA')

        List() {
          ForEach(this.flaws, (f: AgvFlaw, idx: number) => {
            ListItem() {
              Row() {
                Text('' + (idx + 1)).fontSize(11).fontColor('#909399').width(36).textAlign(TextAlign.Center)
                Text(f.flawName || '--').fontSize(11).fontColor('#303133').width(90).maxLines(1)
                Text(f.flawType || '--').fontSize(11).fontColor('#606266').width(80).maxLines(1)
                Text(f.level || '--').fontSize(11).fontColor('#909399').width(50).textAlign(TextAlign.Center)
                Text(((f.flawDistance || 0) !== 0 ? '' + f.flawDistance : '--')).fontSize(11).fontColor('#303133').width(60)
                Text(f.confirmed ? '已确认' : '待确认').fontSize(10)
                  .fontColor(f.confirmed ? '#67C23A' : '#E6A23C')
                  .width(60)
                Text(f.flawDesc || '--').fontSize(11).fontColor('#606266').width(100).maxLines(1)
                Text(f.createTime || '--').fontSize(10).fontColor('#909399').width(120)
                Blank()
              }.width('100%').padding({ top: 5, bottom: 5, left: 8, right: 8 })
              .border({ width: { bottom: 1 }, color: '#F5F5F5' })
              .onClick(() => { this.selectFlaw(f); })
            }
          })
        }.layoutWeight(1)
      }
      .layoutWeight(0.45).margin({ top: 5 }).padding({ left: 12, right: 12, bottom: 12 })
      .backgroundColor('#FFFFFF').borderRadius(6)
    }
    .width('100%').height('100%').backgroundColor('#F0F2F5')
  }

  @Builder infoRow(lbl: string, val: string) {
    Row() {
      Text(lbl).fontSize(11).fontColor('#909399').width(80)
      Text(val).fontSize(11).fontColor('#303133').fontWeight(FontWeight.Medium)
    }.width('100%').padding({ top: 3, bottom: 3 })
    .border({ width: { bottom: 1 }, color: 'rgba(0,0,0,0.03)' })
  }
}
