import 'package:wick/database/service.dart';
import 'package:wick/model/setting_entity.dart';

class SettingService {
  Future<void> createSetting(SettingEntity setting) async {
    var laconic = DatabaseService.instance.laconic;
    var json = setting.toJson();
    json.remove('id');
    await laconic.table('settings').insert([json]);
  }

  Future<SettingEntity?> getSetting() async {
    var laconic = DatabaseService.instance.laconic;
    var settings = await laconic.table('settings').get();
    if (settings.isEmpty) return null;
    return SettingEntity.fromJson(settings.first.toMap());
  }

  Future<void> updateSetting(SettingEntity setting) async {
    var laconic = DatabaseService.instance.laconic;
    await laconic
        .table('settings')
        .where('id', setting.id)
        .update(setting.toJson());
  }
}
