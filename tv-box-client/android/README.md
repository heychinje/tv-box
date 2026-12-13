<<<<<<<<<<<<<<json接口示例>>>>>>>>>>>>>
# TVBox

Version: **1.0.0** (`versionCode` 1).

## Local project notes

This is the Android TV client project. Local changes add Bonjour discovery for the Mac TVBoxServer, a startup status screen and optional countdown, manual LAN scanning, confirmation and validation before switching to a discovered configuration, rollback to the prior address, and configuration load timestamps. The original upstream Git metadata was removed when this project was archived into the parent `tv-box` repository.

To build the Java flavor, configure the Android SDK/JDK on this Mac and run `./gradlew assembleJavaDebug`. `local.properties`, signing keys, and generated build output are intentionally not part of the public repository.

=== Source Code - Editing the app default settings ===

    //searchable:搜索开关	        0:关闭 1:启用
    //filterable:首页可选	        0:否 1:是
    //playerType:播放器类型	        0:系统 1:IJK 2:EXO
    //采集接口类型		        0:xml 1:json 3:jar 4:remote
    //parses解析类型		        0:嗅探,自带播放器 1:解析,返回直链
    //直播参数说明                   ua:用户自定义ua epg:节目网址 logo:台标网址

    {
	"spider": "./your.jar",
	"wallpaper": "./api/img",
	"sites": [],
	"parses": [],
	"hosts": [
		"cache.ott.ystenlive.itv.cmvideo.cn=base-v4-free-mghy.e.cdn.chinamobile.com",
		"cache.ott.bestlive.itv.cmvideo.cn=ip"
	],
	"lives": [],
	"rules": [],
	"doh": [
		{
			"name": "騰訊",
			"url": "https://doh.pub/dns-query"
		},
		{
			"name": "阿里",
			"url": "https://dns.alidns.com/dns-query"
		},
		{
			"name": "360",
			"url": "https://doh.360.cn/dns-query"
		}
	]
    }
