## Why

在全局模式下，当订阅中有多个策略组时，GLOBAL 可能在列表下方，甚至不在右键菜单的前六项内。只看子组名称也无法判断当前选择。

## What Changes

- 在全局模式的代理页首行直接显示 GLOBAL 与当前选择链，保留原有交互。
- 全局模式的右键菜单优先展示可用的 GLOBAL，仍最多六组。

## Capabilities

### New Capabilities

- `global-exit-presentation`：全局模式的首屏出口与快捷菜单展示。

## Impact

仅调整面板和快捷菜单展示，不修改订阅、配置或核心的路由与选择逻辑。
