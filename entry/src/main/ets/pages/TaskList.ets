import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import {
  fetchTaskList, startTask, endTask, uploadTask, deleteTask, createTask,
  AgvTask
} from './AgvApi';

class ExecParams {
  taskId: number = 0;
  taskCode: string = '';

  constructor(tid: number, tcode: string) {
    this.taskId = tid;
    this.taskCode = tcode;
  }
}

class FilterParams {
  key: string = '';
  value: string = '';

  constructor(key: string, value: string) {
    this.key = key;
    this.value = value;
  }
}

class CreateBody {
  taskName: string = '';
  taskCode: string = '';
  startPos: string = '';
  taskTrip: string = '';
  creator: string = '';
  executor: string = '';
  remark: string = '';

  constructor(name: string, code: string, pos: string, trip: string, creator: string, executor: string, remark: string) {
    this.taskName = name;
    this.taskCode = code;
    this.startPos = pos;
    this.taskTrip = trip;
    this.creator = creator;
    this.executor = executor;
    this.remark = remark;
  }
}

@Entry
@Component
struct TaskListPage {
  // Search
  @State sCode: string = '';
  @State sCreator: string = '';
  @State sExecutor: string = '';
  @State sStatus: string = '';
  @State sDateFrom: string = '';
  @State sDateTo: string = '';
  // Data
  @State tasks: AgvTask[] = [];
  @State loading: boolean = false;
  @State statsText: string = '--';
  @State allRows: AgvTask[] = [];
  @State dateFilterActive: boolean = false;
  // Pagination
  @State page: number = 1;
  @State pageSize: number = 20;
  @State total: number = 0;
  // Dialogs
  @State detailVisible: boolean = false;
  @State createVisible: boolean = false;
  @State currentTask: AgvTask = new AgvTask();
  // Create form
  @State cfName: string = '';
  @State cfCode: string = '';
  @State cfPos: string = '';
  @State cfTrip: string = '';
  @State cfCreator: string = '';
  @State cfExecutor: string = '';
  @State cfRemark: string = '';
  @State cfMsg: string = '';

  aboutToAppear(): void {
    this.loadData();
  }

  filterByDate(rows: AgvTask[]): AgvTask[] {
    if (!this.sDateFrom && !this.sDateTo) return rows;
    const result: AgvTask[] = [];
    for (let i = 0; i < rows.length; i++) {
      const t = rows[i];
      const ds = t.execTime || '';
      if (!ds) continue;
      const dp = ds.substring(0, 10);
      if (this.sDateFrom && dp < this.sDateFrom) continue;
      if (this.sDateTo && dp > this.sDateTo) continue;
      result.push(t);
    }
    return result;
  }

  async loadData(): Promise<void> {
    this.loading = true;
    const hasDate = !!(this.sDateFrom || this.sDateTo);
    this.dateFilterActive = hasDate;
    const ps = hasDate ? 500 : this.pageSize;
    const pn = hasDate ? 1 : this.page;
    const filters: Record<string, string> = {};
    if (this.sCode.trim()) filters['taskCode'] = this.sCode.trim();
    if (this.sCreator.trim()) filters['creator'] = this.sCreator.trim();
    if (this.sExecutor.trim()) filters['executor'] = this.sExecutor.trim();
    if (this.sStatus) filters['taskStatus'] = this.sStatus;

    // First page: also fetch patrol tasks
    if (!hasDate && this.page === 1) {
      const filtersA: Record<string, string> = {};
      filtersA['taskStatus'] = '巡视中';
      const results = await Promise.all([
        fetchTaskList(1, 100, filtersA),
        fetchTaskList(pn, ps, filters)
      ]);
      const patrolResult = results[0];
      const normalResult = results[1];
      const patrolIds: number[] = [];
      for (let i = 0; i < patrolResult.rows.length; i++) {
        patrolIds.push(patrolResult.rows[i].id);
      }
      const filteredB: AgvTask[] = [];
      for (let i = 0; i < normalResult.rows.length; i++) {
        if (patrolIds.indexOf(normalResult.rows[i].id) === -1) {
          filteredB.push(normalResult.rows[i]);
        }
      }
      this.tasks = patrolResult.rows.concat(filteredB);
      this.total = normalResult.total;
      this.statsText = '共 ' + this.total + ' 条 | 第 1 页 | 巡视中置顶';
    } else {
      const result = await fetchTaskList(pn, ps, filters);
      if (hasDate) {
        this.allRows = result.rows;
        const filtered = this.filterByDate(result.rows);
        this.tasks = filtered;
        this.total = result.total;
        this.statsText = '共 ' + result.total + ' 条 | 日期筛选: ' + filtered.length + ' 条';
      } else {
        this.tasks = result.rows;
        this.total = result.total;
        this.statsText = '共 ' + result.total + ' 条 | 第 ' + this.page + ' 页';
      }
    }
    this.loading = false;
  }

  onSearch(): void {
    this.page = 1;
    this.loadData();
  }

  onReset(): void {
    this.sCode = ''; this.sCreator = ''; this.sExecutor = ''; this.sStatus = '';
    this.sDateFrom = ''; this.sDateTo = '';
    this.dateFilterActive = false; this.allRows = [];
    this.page = 1;
    this.loadData();
  }

  goPage(n: number): void {
    if (this.dateFilterActive) return;
    const tp = Math.ceil(this.total / this.pageSize) || 1;
    if (n < 1 || n > tp) return;
    this.page = n;
    this.loadData();
  }

  getStatusColor(s: string): string {
    if (s === '待巡视') return '#D2991D';
    if (s === '巡视中') return '#409EFF';
    if (s === '待上传') return '#909399';
    if (s === '已完成') return '#67C23A';
    return '#909399';
  }

  getActions(t: AgvTask): string[] {
    const s = t.taskStatus;
    if (s === '待巡视') return ['view', 'edit', 'start', 'delete'];
    if (s === '巡视中') return ['view', 'complete', 'abort'];
    if (s === '待上传') return ['view', 'upload', 'delete'];
    if (s === '已完成') return ['view'];
    return ['view'];
  }

  actionLabel(a: string): string {
    if (a === 'view') return '详情';
    if (a === 'edit') return '编辑';
    if (a === 'start') return '启动';
    if (a === 'delete') return '删除';
    if (a === 'complete') return '完成';
    if (a === 'abort') return '中止';
    if (a === 'upload') return '上传';
    return a;
  }

  actionColor(a: string): string {
    if (a === 'start') return '#67C23A';
    if (a === 'complete') return '#67C23A';
    if (a === 'delete') return '#F56C6C';
    if (a === 'abort') return '#E6A23C';
    if (a === 'upload') return '#409EFF';
    return '#409EFF';
  }

  async doAction(action: string, t: AgvTask): Promise<void> {
    let ok = false;
    if (action === 'view') {
      this.currentTask = t; this.detailVisible = true; return;
    }
    if (action === 'start') {
      ok = await startTask(t.id);
      if (ok) {
        router.pushUrl({ url: 'pages/ExecutePage', params: new ExecParams(t.id, t.taskCode) });
        return;
      }
    }
    else if (action === 'complete') ok = await endTask(t.id, false);
    else if (action === 'abort') ok = await endTask(t.id, true);
    else if (action === 'upload') ok = await uploadTask(t.id);
    else if (action === 'delete') ok = await deleteTask(t.id);
    else if (action === 'edit') {
      promptAction.showToast({ message: '编辑功能待移植', duration: 1500 }); return;
    }
    if (ok) {
      promptAction.showToast({ message: this.actionLabel(action) + '成功', duration: 1500 });
      this.loadData();
    } else {
      promptAction.showToast({ message: this.actionLabel(action) + '失败', duration: 1500 });
    }
  }

  // Create task
  openCreate(): void {
    this.cfName = ''; this.cfCode = ''; this.cfPos = ''; this.cfTrip = '';
    this.cfCreator = ''; this.cfExecutor = ''; this.cfRemark = ''; this.cfMsg = '';
    this.createVisible = true;
  }

  async doCreate(andStart: boolean): Promise<void> {
    if (!this.cfName) { this.cfMsg = '请输入任务名称'; return; }
    if (!this.cfPos) { this.cfMsg = '请输入起始地点'; return; }
    if (!this.cfTrip) { this.cfMsg = '请输入任务距离'; return; }
    if (!this.cfCreator) { this.cfMsg = '请输入创建人'; return; }
    if (!this.cfExecutor) { this.cfMsg = '请输入执行人'; return; }

    const body: Record<string, string> = {};
    body['taskName'] = this.cfName.trim();
    body['taskCode'] = this.cfCode.trim();
    body['startPos'] = this.cfPos.trim();
    body['taskTrip'] = this.cfTrip.trim();
    body['creator'] = this.cfCreator.trim();
    body['executor'] = this.cfExecutor.trim();
    body['remark'] = this.cfRemark.trim();

    const ok = await createTask(body);
    if (ok) {
      this.createVisible = false;
      promptAction.showToast({ message: '任务创建成功', duration: 1500 });
      if (andStart) {
        const filtersA: Record<string, string> = {};
        filtersA['taskName'] = body['taskName'];
        filtersA['creator'] = body['creator'];
        const result = await fetchTaskList(1, 999, filtersA);
        let newId = 0;
        for (let i = 0; i < result.rows.length; i++) {
          const t = result.rows[i];
          if (t.taskName === body['taskName'] && t.creator === body['creator']) {
            newId = t.id;
          }
        }
        if (newId > 0) {
          const sOk = await startTask(newId);
          promptAction.showToast({ message: sOk ? '任务已启动' : '启动失败', duration: 1500 });
        } else {
          promptAction.showToast({ message: '任务已创建但未找到ID，请手动启动', duration: 2000 });
        }
      }
      this.loadData();
    } else {
      this.cfMsg = '创建失败';
    }
  }

  @Builder buildDetailDialog() {
    Column() {
      Column() {
        Text('任务详情').fontSize(16).fontWeight(FontWeight.Bold).padding(16)
        Divider().color('#E4E7ED')
        Column() {
          this.infoRow('任务编号', this.currentTask.taskCode)
          this.infoRow('任务名称', this.currentTask.taskName)
          this.infoRow('起始地点', this.currentTask.startPos)
          this.infoRow('任务距离', this.currentTask.taskTrip + ' 米')
          this.infoRow('创建人', this.currentTask.creator)
          this.infoRow('执行人', this.currentTask.executor || '未分配')
          this.infoRow('执行时间', this.currentTask.execTime || '--')
          Row() {
            Text('状态').fontSize(12).fontColor('#909399').width(80)
            Text(this.currentTask.taskStatus).fontSize(12).fontColor(this.getStatusColor(this.currentTask.taskStatus))
          }.margin({ bottom: 8 })
        }.padding(16)
        Divider().color('#E4E7ED')
        Row() {
          Button('关闭').fontSize(12).backgroundColor('#FFFFFF').border({ width: 1, color: '#DCDFE6', radius: 4 })
            .padding({ left: 20, right: 20 }).fontColor('#606266')
            .onClick(() => { this.detailVisible = false; })
          if (this.currentTask.taskStatus === '待巡视') {
            Button('启动').fontSize(12).backgroundColor('#67C23A').borderRadius(4)
              .padding({ left: 20, right: 20 }).fontColor('#FFFFFF').margin({ left: 8 })
              .onClick(() => { this.detailVisible = false; this.doAction('start', this.currentTask); })
          }
          if (this.currentTask.taskStatus === '巡视中') {
            Button('进入巡视').fontSize(12).backgroundColor('#409EFF').borderRadius(4)
              .padding({ left: 20, right: 20 }).fontColor('#FFFFFF').margin({ left: 8 })
              .onClick(() => {
                this.detailVisible = false;
                router.pushUrl({ url: 'pages/ExecutePage', params: new ExecParams(this.currentTask.id, this.currentTask.taskCode) });
              })
          }
          if (this.currentTask.taskStatus === '已完成' || this.currentTask.taskStatus === '待上传') {
            Button('查看历史').fontSize(12).backgroundColor('#409EFF').borderRadius(4)
              .padding({ left: 20, right: 20 }).fontColor('#FFFFFF').margin({ left: 8 })
              .onClick(() => {
                this.detailVisible = false;
                router.pushUrl({ url: 'pages/TaskHistory', params: new ExecParams(this.currentTask.id, this.currentTask.taskCode) });
              })
          }
        }.padding(16).justifyContent(FlexAlign.Center)
      }
      .width('85%').backgroundColor('#FFFFFF').borderRadius(12).clip(true)
    }
    .width('100%').height('100%').backgroundColor('rgba(0,0,0,0.5)')
    .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    .onClick(() => { this.detailVisible = false; })
  }

  @Builder buildCreateDialog() {
    Column() {
      Column() {
        Text('新增任务').fontSize(16).fontWeight(FontWeight.Bold).padding(16)
        Divider().color('#E4E7ED')
        Column() {
          Row() {
            Column() { Text('任务名称*').fontSize(11).fontColor('#909399'); TextInput({ text: this.cfName }).fontSize(12).height(36).onChange((v: string) => { this.cfName = v; }) }.layoutWeight(1).margin({ right: 6 })
            Column() { Text('任务编号').fontSize(11).fontColor('#909399'); TextInput({ placeholder: '留空自动生成', text: this.cfCode }).fontSize(12).height(36).onChange((v: string) => { this.cfCode = v; }) }.layoutWeight(1)
          }.margin({ bottom: 8 })

          Row() {
            Column() { Text('起始地点*').fontSize(11).fontColor('#909399'); TextInput({ text: this.cfPos }).fontSize(12).height(36).onChange((v: string) => { this.cfPos = v; }) }.layoutWeight(1).margin({ right: 6 })
            Column() { Text('任务距离(m)*').fontSize(11).fontColor('#909399'); TextInput({ text: this.cfTrip }).fontSize(12).height(36).onChange((v: string) => { this.cfTrip = v; }) }.layoutWeight(1)
          }.margin({ bottom: 8 })

          Row() {
            Column() { Text('创建人*').fontSize(11).fontColor('#909399'); TextInput({ text: this.cfCreator }).fontSize(12).height(36).onChange((v: string) => { this.cfCreator = v; }) }.layoutWeight(1).margin({ right: 6 })
            Column() { Text('执行人*').fontSize(11).fontColor('#909399'); TextInput({ text: this.cfExecutor }).fontSize(12).height(36).onChange((v: string) => { this.cfExecutor = v; }) }.layoutWeight(1)
          }.margin({ bottom: 8 })

          Text('备注').fontSize(11).fontColor('#909399')
          TextInput({ placeholder: '可选备注', text: this.cfRemark }).fontSize(12).height(50).onChange((v: string) => { this.cfRemark = v; })
        }.padding(16)

        if (this.cfMsg) {
          Text(this.cfMsg).fontSize(12).fontColor('#F56C6C').padding({ left: 16, right: 16, bottom: 8 })
        }

        Divider().color('#E4E7ED')
        Row() {
          Button('取消').fontSize(12).backgroundColor('#FFFFFF').border({ width: 1, color: '#DCDFE6', radius: 4 }).padding({ left: 20, right: 20 })
            .fontColor('#606266').onClick(() => { this.createVisible = false; })
          Button('保存任务').fontSize(12).backgroundColor('#409EFF').borderRadius(4).padding({ left: 20, right: 20 })
            .fontColor('#FFFFFF').margin({ left: 8 }).onClick(() => { this.doCreate(false); })
          Button('保存并启动').fontSize(12).backgroundColor('#67C23A').borderRadius(4).padding({ left: 20, right: 20 })
            .fontColor('#FFFFFF').margin({ left: 8 }).onClick(() => { this.doCreate(true); })
        }.padding(16).justifyContent(FlexAlign.Center)
      }
      .width('90%').backgroundColor('#FFFFFF').borderRadius(12).clip(true)
    }
    .width('100%').height('100%').backgroundColor('rgba(0,0,0,0.5)')
    .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    .onClick(() => { this.createVisible = false; })
  }

  @Builder infoRow(label: string, value: string) {
    Row() {
      Text(label).fontSize(12).fontColor('#909399').width(80)
      Text(value).fontSize(12)
    }.margin({ bottom: 8 })
  }

  build() {
    Stack() {
      Column() {
        // Title bar
        Row() {
          Text('任务列表').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#303133')
          Blank()
          Button('新增任务').fontSize(12).height(32).backgroundColor('#67C23A').fontColor('#FFFFFF')
            .borderRadius(4).padding({ left: 12, right: 12 })
            .onClick(() => { this.openCreate(); })
        }
        .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 8 })
        .backgroundColor('#FFFFFF')

        // Search bar
        Column() {
          Row() {
            Text('编号').fontSize(11).fontColor('#909399').width(40)
            TextInput({ placeholder: '模糊搜索', text: this.sCode })
              .fontSize(12).height(32).layoutWeight(1)
              .onChange((v: string) => { this.sCode = v; })
            Text('创建人').fontSize(11).fontColor('#909399').width(50).margin({ left: 8 })
            TextInput({ placeholder: '输入', text: this.sCreator })
              .fontSize(12).height(32).layoutWeight(1)
              .onChange((v: string) => { this.sCreator = v; })
          }.width('100%').margin({ bottom: 6 })

          Row() {
            Text('执行人').fontSize(11).fontColor('#909399').width(40)
            TextInput({ placeholder: '输入', text: this.sExecutor })
              .fontSize(12).height(32).layoutWeight(1)
              .onChange((v: string) => { this.sExecutor = v; })
            Text('状态').fontSize(11).fontColor('#909399').width(40).margin({ left: 8 })
            TextInput({ placeholder: '全部', text: this.sStatus })
              .fontSize(12).height(32).layoutWeight(1)
              .onChange((v: string) => { this.sStatus = v; })
          }.width('100%').margin({ bottom: 6 })

          Row() {
            Button('搜索').fontSize(12).height(32).backgroundColor('#409EFF').fontColor('#FFFFFF')
              .borderRadius(4).padding({ left: 16, right: 16 })
              .onClick(() => { this.onSearch(); })
              .margin({ right: 8 })
            Button('重置').fontSize(12).height(32).backgroundColor('#FFFFFF').fontColor('#606266')
              .border({ width: 1, color: '#DCDFE6', radius: 4 }).padding({ left: 16, right: 16 })
              .onClick(() => { this.onReset(); })
          }
        }
        .width('100%').padding(12).backgroundColor('#FFFFFF')
        .border({ width: { bottom: 1 }, color: '#E4E7ED' })

        // Stats
        Text(this.statsText).fontSize(11).fontColor('#909399')
          .width('100%').padding(8).textAlign(TextAlign.Center)
          .backgroundColor('#FFFFFF')

        // Table
        List() {
          // Header
          ListItem() {
            Row() {
              Text('序号').fontSize(11).fontColor('#909399').width(36).textAlign(TextAlign.Center)
              Text('编号').fontSize(11).fontColor('#909399').width(100)
              Text('名称').fontSize(11).fontColor('#909399').width(80)
              Text('状态').fontSize(11).fontColor('#909399').width(56).textAlign(TextAlign.Center)
              Text('操作').fontSize(11).fontColor('#909399').layoutWeight(1).textAlign(TextAlign.Center)
            }.width('100%').padding({ top: 6, bottom: 6, left: 4, right: 4 })
          }
          .backgroundColor('#FAFAFA')

          // Rows
          ForEach(this.tasks, (t: AgvTask, index: number) => {
            ListItem() {
              Row() {
                Text('' + (index + 1)).fontSize(11).fontColor('#909399').width(36).textAlign(TextAlign.Center)
                Text(t.taskCode || '--').fontSize(11).fontColor('#303133').width(100)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(t.taskName || '--').fontSize(11).fontColor('#303133').width(80)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(t.taskStatus || '--').fontSize(10).fontColor(this.getStatusColor(t.taskStatus)).width(56)
                  .textAlign(TextAlign.Center).padding({ left: 2, right: 2 })

                Row() {
                  ForEach(this.getActions(t), (a: string) => {
                    Button(this.actionLabel(a))
                      .fontSize(10).height(26).padding({ left: 6, right: 6 })
                      .backgroundColor('transparent').fontColor(this.actionColor(a))
                      .borderRadius(3)
                      .onClick(() => { this.doAction(a, t); })
                  })
                }
                .layoutWeight(1).justifyContent(FlexAlign.Center)
              }
              .width('100%').padding({ top: 4, bottom: 4, left: 4, right: 4 })
              .border({ width: { bottom: 1 }, color: '#F5F5F5' })
            }
          })
        }
        .layoutWeight(1)
        .width('100%').backgroundColor('#FFFFFF')

        // Pagination
        if (!this.dateFilterActive) {
          Row() {
            Button('上一页').fontSize(11).height(30).padding({ left: 10, right: 10 }).backgroundColor('#FFFFFF')
              .border({ width: 1, color: '#DCDFE6', radius: 4 }).fontColor('#606266')
              .enabled(this.page > 1).onClick(() => { this.goPage(this.page - 1); })
            Text('' + this.page + ' / ' + (Math.ceil(this.total / this.pageSize) || 1))
              .fontSize(11).fontColor('#909399').margin({ left: 8, right: 8 })
            Button('下一页').fontSize(11).height(30).padding({ left: 10, right: 10 }).backgroundColor('#FFFFFF')
              .border({ width: 1, color: '#DCDFE6', radius: 4 }).fontColor('#606266')
              .enabled(this.page * this.pageSize < this.total)
              .onClick(() => { this.goPage(this.page + 1); })
          }
          .width('100%').padding(10).justifyContent(FlexAlign.Center).backgroundColor('#FFFFFF')
        } else {
          Text('已加载全部 ' + this.allRows.length + ' 条，筛选出 ' + this.tasks.length + ' 条')
            .fontSize(11).fontColor('#909399').width('100%').padding(10)
            .textAlign(TextAlign.Center).backgroundColor('#FFFFFF')
        }
      }
      .width('100%').height('100%').backgroundColor('#F0F2F5')

      // Dialogs
      if (this.detailVisible) { this.buildDetailDialog() }
      if (this.createVisible) { this.buildCreateDialog() }
    }
  }
}
