# 微信输入法装平板（2026-12-28 16:06–16:10）

老何：要么装微信输入法，好像它自带键盘。查实并装好，差老何在设置里添加一次。

## 自带键盘核查（如实报）
- 微信输入法 Mac 版**没有屏幕/软键盘**：官网包二进制字符串查无屏幕键盘/软键盘/虚拟键盘功能，它是实体键盘拼音/双拼/五笔 + 语音输入。手机版才有触控键盘。
- 所以装它解决的是拼音词库和语音打字；触控打字仍靠胖熊猫键盘（PadKeysIM，已在启用列表）面板。

## 已装实数
- 官网 z.weixin.qq.com 官方包：WeType <IP已打码>，主体包 341,736,804 字节，md5 与官网 install_info 一致（4db47fe6…），腾讯 Developer ID 签名 + 公证，spctl accepted，universal 双架构。
- 已装平板 `/Library/Input Methods/WeType.app`（610M，root:staff），平板上 codesign 深验 SIGN_OK，版本 3.0.4，Bundle ID com.tencent.inputmethod.wetype。安装包临时文件已清。
- 注册实读：register status=0，微信输入法 pinyin 模式 enabled=true selectable=true；WeType 进程已启动在跑（pid 45593）。
- 启用偏好已写入 HIToolbox（wetype 两条回读在位）。

## 卡点：差老何点一次（系统同意门，远程代不了）
- 远程 select 报 -50，当前输入源仍系统拼音 SCIM.ITABC。第三方输入法首次启用必须用户在设置里亲手添加，TISEnable 不落盘、偏好直写也选不上（与 PadKeysIM 同型）。
- 键盘设置页已弹到平板屏幕：系统设置 → 键盘 → 文本输入「输入法」栏点「编辑…/+」→ 简体中文 → 选「微信输入法」添加。
- 添加后菜单栏输入法切到微信输入法即可；语音输入按 fn 说话（麦克风已修）。我方添加后立刻回读当前输入源验证。

## 未实测
- 未添加前拼音上屏、语音输入未真机验；不报已能打字。
