import { http } from '@kit.NetworkKit';

export const BASE_URL = 'http://192.168.2.57/prod-api';

export class AgvStatus {
  isRunning: boolean = false;
  currentPosition: number = 0;
  sysTime: string = '--';
}

export class CheckResult {
  key: string = '';
  label: string = '';
  solution: string = '';
  status: number = 0; // 0=loading, 1=success, 2=error
  expanded: boolean = false;
}

// ===== AGV 操控 =====
export async function sendCommand(action: string): Promise<string> {
  try {
    const req = http.createHttp();
    const url = BASE_URL + '/agv/movement/' + action;
    const resp = await req.request(url, {
      method: http.RequestMethod.POST,
      expectDataType: http.HttpDataType.STRING,
      header: { 'Content-Type': 'application/json' },
      connectTimeout: 3000,
      readTimeout: 3000
    });
    req.destroy();
    return resp.responseCode === 200 ? 'OK' : 'HTTP ' + resp.responseCode;
  } catch (e) {
    return 'Error: ' + (e as Error).message;
  }
}

export async function heartbeat(): Promise<AgvStatus | null> {
  try {
    const req = http.createHttp();
    const resp = await req.request(BASE_URL + '/agv/movement/heartbeat', {
      method: http.RequestMethod.GET,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 3000,
      readTimeout: 3000
    });
    req.destroy();

    if (resp.responseCode !== 200) {
      return null;
    }

    const rawText: string = resp.result as string;
    const body: Record<string, Object> = JSON.parse(rawText) as Record<string, Object>;

    const dataObj: Record<string, Object> = (body['data'] !== undefined && body['data'] !== null)
      ? (body['data'] as Record<string, Object>)
      : body;

    const status = new AgvStatus();
    if (dataObj['isRunning'] !== undefined && dataObj['isRunning'] !== null) {
      status.isRunning = dataObj['isRunning'] as boolean;
    }
    if (dataObj['currentPosition'] !== undefined && dataObj['currentPosition'] !== null) {
      status.currentPosition = dataObj['currentPosition'] as number;
    }
    if (dataObj['sysTime'] !== undefined && dataObj['sysTime'] !== null) {
      status.sysTime = dataObj['sysTime'] as string;
    }
    return status;
  } catch (e) {
    return null;
  }
}

// ===== 系统自检 =====
export function getCheckItems(): CheckResult[] {
  return [
    { key: 'fs', label: '正在检查系统文件完整性', solution: '解决方案：请重新安装本系统。', status: 0, expanded: false },
    { key: 'db', label: '正在检测数据库系统连接', solution: '解决方案：请检查数据库连接设置是否正确。', status: 0, expanded: false },
    { key: 'agv', label: '正在与车辆控制系统通信', solution: '解决方案：请检查巡检车IP与端口配置是否正确。', status: 0, expanded: false },
    { key: 'cam', label: '正在检测摄像头通道状态', solution: '解决方案：请检查摄像头IP及账号密码是否正确。', status: 0, expanded: false },
  ];
}

export async function runSystemCheck(items: CheckResult[]): Promise<boolean> {
  const endpoints = ['/system/check/fs', '/system/check/db', '/system/check/agv', '/system/check/cam'];

  for (let i = 0; i < items.length; i++) {
    items[i].status = 0; // loading
    items[i].expanded = false;
  }

  for (let i = 0; i < items.length; i++) {
    try {
      const req = http.createHttp();
      const resp = await req.request(BASE_URL + endpoints[i], {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 5000,
        readTimeout: 5000
      });
      req.destroy();

      if (resp.responseCode === 200) {
        const text = resp.result as string;
        const data = JSON.parse(text) as Record<string, Object>;
        const ok = data['code'] === 200 || data['code'] === 0;
        items[i].status = ok ? 1 : 2;
      } else {
        items[i].status = 2;
      }
    } catch (e) {
      items[i].status = 2; // error
    }
    if (items[i].status === 2) {
      items[i].expanded = true;
    }
  }

  return items.every((c: CheckResult) => c.status === 1);
}

// ===== 任务相关 =====
export class AgvTask {
  id: number = 0;
  taskCode: string = '';
  taskName: string = '';
  startPos: string = '';
  taskTrip: string = '';
  creator: string = '';
  executor: string = '';
  execTime: string = '';
  endTime: string = '';
  taskStatus: string = '';
  round: number = 0;
  remark: string = '';
}

export class TaskListResult {
  total: number = 0;
  rows: AgvTask[] = [];
}

export async function fetchTaskList(pageNum: number, pageSize: number,
  filters: Record<string, string>): Promise<TaskListResult> {
  const result = new TaskListResult();
  try {
    let url = BASE_URL + '/agv/task/list?pageNum=' + pageNum + '&pageSize=' + pageSize;
    const keys = ['taskCode', 'creator', 'executor', 'taskStatus'];
    for (let k of keys) {
      if (filters[k]) {
        url += '&' + k + '=' + encodeURIComponent(filters[k]);
      }
    }

    const req = http.createHttp();
    const resp = await req.request(url, {
      method: http.RequestMethod.GET,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 5000,
      readTimeout: 5000
    });
    req.destroy();

    if (resp.responseCode === 200) {
      const body = JSON.parse(resp.result as string) as Record<string, Object>;
      result.total = (body['total'] as number) || 0;
      const rows = body['rows'] as Object[];
      if (rows) {
        result.rows = rows.map((r: Object) => {
          const t = r as Record<string, Object>;
          const task = new AgvTask();
          task.id = (t['id'] as number) || 0;
          task.taskCode = (t['taskCode'] as string) || '';
          task.taskName = (t['taskName'] as string) || '';
          task.startPos = (t['startPos'] as string) || '';
          task.taskTrip = (t['taskTrip'] as string) || '';
          task.creator = (t['creator'] as string) || '';
          task.executor = (t['executor'] as string) || '';
          task.execTime = (t['execTime'] as string) || '';
          task.endTime = (t['endTime'] as string) || '';
          task.taskStatus = (t['taskStatus'] as string) || '';
          task.round = (t['round'] as number) || 0;
          task.remark = (t['remark'] as string) || '';
          return task;
        });
      }
    }
  } catch (e) {
    // silent
  }
  return result;
}

export async function apiPost(url: string): Promise<boolean> {
  try {
    const req = http.createHttp();
    const resp = await req.request(BASE_URL + url, {
      method: http.RequestMethod.POST,
      expectDataType: http.HttpDataType.STRING,
      header: { 'Content-Type': 'application/json' },
      connectTimeout: 5000,
      readTimeout: 5000
    });
    req.destroy();
    return resp.responseCode === 200;
  } catch (e) {
    return false;
  }
}

export async function startTask(id: number): Promise<boolean> {
  return apiPost('/agv/task/start/' + id);
}

export async function endTask(id: number, isAbort: boolean): Promise<boolean> {
  return apiPost('/agv/task/end/' + id + '?isAbort=' + (isAbort ? 'true' : 'false'));
}

export async function uploadTask(id: number): Promise<boolean> {
  return apiPost('/agv/task/upload/' + id);
}

export async function deleteTask(id: number): Promise<boolean> {
  try {
    const req = http.createHttp();
    const resp = await req.request(BASE_URL + '/agv/task/' + id, {
      method: http.RequestMethod.DELETE,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 5000,
      readTimeout: 5000
    });
    req.destroy();
    return resp.responseCode === 200;
  } catch (e) {
    return false;
  }
}

export async function createTask(form: Record<string, string>): Promise<boolean> {
  try {
    const req = http.createHttp();
    const resp = await req.request(BASE_URL + '/agv/task', {
      method: http.RequestMethod.POST,
      expectDataType: http.HttpDataType.STRING,
      header: { 'Content-Type': 'application/json' },
      extraData: JSON.stringify(form),
      connectTimeout: 5000,
      readTimeout: 5000
    });
    req.destroy();
    return resp.responseCode === 200;
  } catch (e) {
    return false;
  }
}

// ===== 缺陷相关 =====
export class AgvFlaw {
  id: number = 0;
  taskId: number = 0;
  flawName: string = '';
  flawType: string = '';
  flawDistance: number = 0;
  confirmed: boolean | null = null;
  uploaded: boolean = false;
  createTime: string = '';
  flawDesc: string = '';
  flawImageUrl: string = '';
  level: string = '';
  flawLength: number = 0;
  flawArea: number = 0;
  countNum: number = 0;
}

export async function fetchFlawList(taskId: number): Promise<AgvFlaw[]> {
  const result: AgvFlaw[] = [];
  try {
    const req = http.createHttp();
    const resp = await req.request(
      BASE_URL + '/agv/flaw/list?taskId=' + taskId + '&pageNum=1&pageSize=999',
      { method: http.RequestMethod.GET, expectDataType: http.HttpDataType.STRING, connectTimeout: 5000, readTimeout: 5000 }
    );
    req.destroy();
    if (resp.responseCode === 200) {
      const body = JSON.parse(resp.result as string) as Record<string, Object>;
      const rows = body['rows'] as Object[];
      if (rows) {
        for (let i = 0; i < rows.length; i++) {
          const r = rows[i] as Record<string, Object>;
          const f = new AgvFlaw();
          f.id = (r['id'] as number) || 0;
          f.taskId = (r['taskId'] as number) || 0;
          f.flawName = (r['flawName'] as string) || '';
          f.flawType = (r['flawType'] as string) || '';
          f.flawDistance = (r['flawDistance'] as number) || 0;
          f.confirmed = r['confirmed'] !== null ? (r['confirmed'] as boolean) : null;
          f.uploaded = (r['uploaded'] as boolean) || false;
          f.createTime = (r['createTime'] as string) || '';
          f.flawDesc = (r['flawDesc'] as string) || '';
          f.flawImageUrl = (r['flawImageUrl'] as string) || '';
          f.level = (r['level'] as string) || '';
          f.flawLength = (r['flawLength'] as number) || 0;
          f.flawArea = (r['flawArea'] as number) || 0;
          f.countNum = (r['countNum'] as number) || 0;
          result.push(f);
        }
      }
    }
  } catch (e) { /* silent */ }
  return result;
}

export async function fetchTaskDetail(taskId: number): Promise<AgvTask> {
  const task = new AgvTask();
  try {
    const req = http.createHttp();
    const resp = await req.request(BASE_URL + '/agv/task/' + taskId, {
      method: http.RequestMethod.GET, expectDataType: http.HttpDataType.STRING, connectTimeout: 5000, readTimeout: 5000
    });
    req.destroy();
    if (resp.responseCode === 200) {
      const body = JSON.parse(resp.result as string) as Record<string, Object>;
      const t = body['data'] as Record<string, Object>;
      if (t) {
        task.id = (t['id'] as number) || 0;
        task.taskCode = (t['taskCode'] as string) || '';
        task.taskName = (t['taskName'] as string) || '';
        task.startPos = (t['startPos'] as string) || '';
        task.taskTrip = (t['taskTrip'] as string) || '';
        task.creator = (t['creator'] as string) || '';
        task.executor = (t['executor'] as string) || '';
        task.execTime = (t['execTime'] as string) || '';
        task.endTime = (t['endTime'] as string) || '';
        task.taskStatus = (t['taskStatus'] as string) || '';
      }
    }
  } catch (e) { /* silent */ }
  return task;
}

export const STREAM_BASE = 'http://192.168.2.57:8088';
export const CAM_HLS: string[] = [
  STREAM_BASE + '/hls_output/cam1/index.m3u8',
  STREAM_BASE + '/hls_output/cam2/index.m3u8',
  STREAM_BASE + '/hls_output/cam3/index.m3u8',
  STREAM_BASE + '/hls_output/cam4/index.m3u8',
];
