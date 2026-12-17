// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'planned_meal.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PlannedMeal {

 DateTime get day; String get recipeId;
/// Create a copy of PlannedMeal
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PlannedMealCopyWith<PlannedMeal> get copyWith => _$PlannedMealCopyWithImpl<PlannedMeal>(this as PlannedMeal, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PlannedMeal;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PlannedMeal&&(identical(other.day, _this.day) || other.day == _this.day)&&(identical(other.recipeId, _this.recipeId) || other.recipeId == _this.recipeId));
}


@override
int get hashCode {
  final _this = this as PlannedMeal;
  return Object.hash(runtimeType,_this.day,_this.recipeId);
}

@override
String toString() {
  final _this = this as PlannedMeal;
  return 'PlannedMeal(day: ${_this.day}, recipeId: ${_this.recipeId})';
}


}

/// @nodoc
abstract mixin class $PlannedMealCopyWith<$Res>  {
  factory $PlannedMealCopyWith(PlannedMeal value, $Res Function(PlannedMeal) _then) = _$PlannedMealCopyWithImpl;
@useResult
$Res call({
 DateTime day, String recipeId
});




}
/// @nodoc
class _$PlannedMealCopyWithImpl<$Res>
    implements $PlannedMealCopyWith<$Res> {
  _$PlannedMealCopyWithImpl(this._self, this._then);

  final PlannedMeal _self;
  final $Res Function(PlannedMeal) _then;

/// Create a copy of PlannedMeal
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? day = null,Object? recipeId = null,}) {
  return _then(PlannedMeal(
day: null == day ? _self.day : day // ignore: cast_nullable_to_non_nullable
as DateTime,recipeId: null == recipeId ? _self.recipeId : recipeId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [PlannedMeal].
extension PlannedMealPatterns on PlannedMeal {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PlannedMeal value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PlannedMeal() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PlannedMeal value)  $default,){
final _that = this;
switch (_that) {
case _PlannedMeal():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PlannedMeal value)?  $default,){
final _that = this;
switch (_that) {
case _PlannedMeal() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DateTime day,  String recipeId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PlannedMeal() when $default != null:
return $default(_that.day,_that.recipeId);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DateTime day,  String recipeId)  $default,) {final _that = this;
switch (_that) {
case _PlannedMeal():
return $default(_that.day,_that.recipeId);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DateTime day,  String recipeId)?  $default,) {final _that = this;
switch (_that) {
case _PlannedMeal() when $default != null:
return $default(_that.day,_that.recipeId);case _:
  return null;

}
}

}

/// @nodoc


class _PlannedMeal implements PlannedMeal {
  const _PlannedMeal({required this.day, required this.recipeId});
  

@override final  DateTime day;
@override final  String recipeId;

/// Create a copy of PlannedMeal
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PlannedMealCopyWith<_PlannedMeal> get copyWith => __$PlannedMealCopyWithImpl<_PlannedMeal>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PlannedMeal&&(identical(other.day, day) || other.day == day)&&(identical(other.recipeId, recipeId) || other.recipeId == recipeId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,day,recipeId);
}

@override
String toString() {
    return 'PlannedMeal(day: $day, recipeId: $recipeId)';
}


}

/// @nodoc
abstract mixin class _$PlannedMealCopyWith<$Res> implements $PlannedMealCopyWith<$Res> {
  factory _$PlannedMealCopyWith(_PlannedMeal value, $Res Function(_PlannedMeal) _then) = __$PlannedMealCopyWithImpl;
@override @useResult
$Res call({
 DateTime day, String recipeId
});




}
/// @nodoc
class __$PlannedMealCopyWithImpl<$Res>
    implements _$PlannedMealCopyWith<$Res> {
  __$PlannedMealCopyWithImpl(this._self, this._then);

  final _PlannedMeal _self;
  final $Res Function(_PlannedMeal) _then;

/// Create a copy of PlannedMeal
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? day = null,Object? recipeId = null,}) {
  return _then(_PlannedMeal(
day: null == day ? _self.day : day // ignore: cast_nullable_to_non_nullable
as DateTime,recipeId: null == recipeId ? _self.recipeId : recipeId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
